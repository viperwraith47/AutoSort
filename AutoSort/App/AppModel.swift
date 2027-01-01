import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers
import AutoSortCore

/// The single source of truth for the UI, and the object that wires the watcher
/// to the routing coordinator.
@MainActor
@Observable
final class AppModel {
    // MARK: Observable state

    var rules: [Rule] = []
    var watchedFolder: FolderReference?
    var activity: [ActivityEntry] = []
    var status: MonitoringStatus = .notConfigured
    var isPaused = false
    var hasCompletedOnboarding = false
    var isBusy = false
    var presentedError: PresentedError?
    var persistenceWarning: PersistenceError?
    var pendingImport: PendingImport?
    var baselineCount = 0

    struct PendingImport: Identifiable {
        let id = UUID()
        var plan: RuleImportPlan
        var authorizedDestinations: [String: FolderReference] = [:]
    }

    // MARK: Dependencies

    @ObservationIgnored private let preferences: AppPreferences
    @ObservationIgnored private let ruleStore: VersionedJSONStore<RuleBook>
    @ObservationIgnored private let bookmarkStore: BookmarkStore
    @ObservationIgnored private let access: FolderAccessManager
    @ObservationIgnored private let activityStore: ActivityStore
    @ObservationIgnored private let watcher: any FolderWatching
    @ObservationIgnored private var coordinatorStorage: RoutingCoordinator?
    @ObservationIgnored private var isMonitoring = false
    @ObservationIgnored private var monitoredRootURL: URL?
    @ObservationIgnored private var activityPump: Task<Void, Never>?

    init(
        storageDirectory: URL,
        preferences: AppPreferences,
        watcher: any FolderWatching = FSEventFolderWatcher()
    ) {
        self.preferences = preferences
        self.watcher = watcher
        self.ruleStore = VersionedJSONStore(fileURL: AppStorageLocations.rulesFile(in: storageDirectory))

        let bookmarkStore = BookmarkStore(
            store: VersionedJSONStore(fileURL: AppStorageLocations.bookmarksFile(in: storageDirectory))
        )
        self.bookmarkStore = bookmarkStore
        self.access = FolderAccessManager(bookmarks: bookmarkStore)
        self.activityStore = ActivityStore(
            store: VersionedJSONStore(fileURL: AppStorageLocations.activityFile(in: storageDirectory))
        )
    }

    /// Creates the coordinator on first use so it can hold `self` as its
    /// environment without an initialisation cycle.
    var coordinator: RoutingCoordinator {
        if let coordinatorStorage { return coordinatorStorage }
        let coordinator = RoutingCoordinator(environment: self, activity: activityStore)
        coordinatorStorage = coordinator
        return coordinator
    }

    /// DEBUG-only storage redirection for UI tests. This changes where AutoSort
    /// keeps *its own* documents; it never grants folder access, so the
    /// authorization rules are unchanged.
    static func resolveStorageDirectory() -> URL {
        #if DEBUG
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "-AutoSortStorageDirectory"),
           index + 1 < arguments.count {
            let url = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }
        #endif
        if let url = try? AppStorageLocations.baseDirectory() { return url }
        return URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    // MARK: Lifecycle

    func bootstrap() async {
        do {
            let book = try ruleStore.load() ?? RuleBook()
            rules = book.rules
            watchedFolder = book.watchedFolder
        } catch let error as PersistenceError {
            persistenceWarning = error
        } catch {
            persistenceWarning = .readFailed(fileName: "rules.json", detail: error.localizedDescription)
        }

        if let storeError = await activityStore.loadError {
            persistenceWarning = persistenceWarning ?? storeError
        }
        await refreshActivity()

        isPaused = preferences.isPaused
        hasCompletedOnboarding = preferences.hasCompletedOnboarding

        if watchedFolder == nil {
            status = .notConfigured
        } else if hasCompletedOnboarding {
            await startMonitoring()
        } else {
            status = .notConfigured
        }
        startActivityPump()
    }

    func completeOnboarding() async {
        hasCompletedOnboarding = true
        preferences.hasCompletedOnboarding = true
        await startMonitoring()
    }

    func shutdownForTermination() {
        activityPump?.cancel()
        watcher.stop()
        let coordinator = coordinatorStorage
        let access = self.access
        let folderID = watchedFolder?.id
        Task {
            await coordinator?.shutdown()
            if let folderID { await access.endAccess(for: folderID) }
        }
    }

    // MARK: Folder selection

    func chooseWatchedFolder() async -> Bool {
        guard let url = FolderPicker.chooseDirectory(
            title: "Choose the folder AutoSort should watch",
            message: "AutoSort only moves files that arrive in this folder after monitoring starts. Existing files are left alone.",
            prompt: "Watch Folder"
        ) else { return false }

        await adoptWatchedFolder(url)
        return true
    }

    func adoptWatchedFolder(_ url: URL) async {
        isBusy = true
        defer { isBusy = false }

        await stopMonitoring()

        let reference = FolderReference(labeling: url)
        do {
            try await access.register(url: url, for: reference.id)
        } catch let error as FolderAccessError {
            presentedError = PresentedError(error)
            status = .needsPermission
            return
        } catch {
            presentedError = PresentedError(
                title: "Folder access",
                message: "AutoSort could not store permission for that folder.",
                recovery: "Choose the folder again."
            )
            status = .needsPermission
            return
        }

        watchedFolder = reference
        await persistRules()
        if hasCompletedOnboarding { await startMonitoring() }
    }

    /// Opens the panel, registers the bookmark, and returns a usable reference.
    /// Called by the rule editor, so a cancelled edit never stores a permission.
    func pickDestinationFolder() async -> FolderReference? {
        guard let url = FolderPicker.chooseDirectory(
            title: "Choose a destination folder",
            message: "Files matched by this rule are moved here. It must be on the same local disk as the watched folder.",
            prompt: "Use Folder"
        ) else { return nil }

        let reference = FolderReference(labeling: url)
        do {
            try await access.register(url: url, for: reference.id)
            return reference
        } catch let error as FolderAccessError {
            presentedError = PresentedError(error)
            return nil
        } catch {
            presentedError = PresentedError(
                title: "Folder access",
                message: "AutoSort could not store permission for that folder.",
                recovery: "Choose the folder again."
            )
            return nil
        }
    }

    // MARK: Monitoring

    func startMonitoring() async {
        guard let folder = watchedFolder else {
            status = .notConfigured
            return
        }
        guard !isMonitoring else { return }

        status = .starting
        do {
            let url = try await access.beginAccess(for: folder.id)
            let coordinator = self.coordinator
            try watcher.start(root: url) { change in
                Task { await coordinator.handle(change) }
            }
            let count = try await coordinator.establishBaseline(at: url)
            baselineCount = count
            monitoredRootURL = url
            isMonitoring = true
            if isPaused {
                await coordinator.pause()
                status = .paused
            } else {
                status = .running
            }
        } catch let error as FolderAccessError {
            isMonitoring = false
            status = .needsPermission
            presentedError = PresentedError(error)
            await access.endAccess(for: folder.id)
        } catch let error as FolderWatchError {
            isMonitoring = false
            status = .failed(error.message)
            presentedError = PresentedError(
                title: "File watcher",
                message: error.message,
                recovery: "Check that the watched folder still exists, then start monitoring again."
            )
            await access.endAccess(for: folder.id)
        } catch let error as FileInspectionError {
            isMonitoring = false
            status = .failed(error.message)
            presentedError = PresentedError(
                title: "File watcher",
                message: error.message,
                recovery: "Re-select the watched folder."
            )
            await access.endAccess(for: folder.id)
        } catch {
            isMonitoring = false
            status = .failed(error.localizedDescription)
            await access.endAccess(for: folder.id)
        }
    }

    func stopMonitoring() async {
        watcher.stop()
        await coordinatorStorage?.shutdown()
        if let folder = watchedFolder {
            await access.endAccess(for: folder.id)
        }
        isMonitoring = false
        monitoredRootURL = nil
        if watchedFolder == nil {
            status = .notConfigured
        }
    }

    func setPaused(_ newValue: Bool) async {
        isPaused = newValue
        preferences.isPaused = newValue

        guard newValue else {
            if isMonitoring {
                await coordinatorStorage?.resume()
                status = .running
            } else {
                await startMonitoring()
            }
            return
        }

        await coordinatorStorage?.pause()
        if isMonitoring { status = .paused }
    }

    func togglePaused() async {
        await setPaused(!isPaused)
    }

    func requestRescan() async {
        guard isMonitoring else { return }
        await coordinatorStorage?.requestRescan()
    }

    /// Re-resolves the watched folder, which is what a "repair permission"
    /// action needs after the folder was moved or access was revoked.
    func repairWatchedFolder() async {
        guard let folder = watchedFolder else {
            _ = await chooseWatchedFolder()
            return
        }
        do {
            _ = try await access.resolvedURL(for: folder.id)
            await startMonitoring()
        } catch {
            _ = await chooseWatchedFolder()
        }
    }

    // MARK: Rules

    func addRule(_ rule: Rule) async {
        rules.append(rule)
        await persistRules()
    }

    func updateRule(_ rule: Rule) async {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[index] = rule
        await persistRules()
    }

    func deleteRules(at offsets: IndexSet) async {
        rules.remove(atOffsets: offsets)
        await persistRules()
    }

    func moveRules(from source: IndexSet, to destination: Int) async {
        rules.move(fromOffsets: source, toOffset: destination)
        await persistRules()
    }

    func setRuleEnabled(_ id: UUID, isEnabled: Bool) async {
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        rules[index].isEnabled = isEnabled
        await persistRules()
    }

    func persistRules() async {
        let book = RuleBook(rules: rules, watchedFolder: watchedFolder)
        let store = ruleStore
        do {
            try await Task.detached(priority: .utility) {
                try store.save(book)
            }.value
        } catch let error as PersistenceError {
            persistenceWarning = error
            presentedError = PresentedError(error)
        } catch {
            presentedError = PresentedError(
                title: "Could not save rules",
                message: error.localizedDescription
            )
        }

        var keep = book.referencedDestinationIDs
        if let watchedFolder { keep.insert(watchedFolder.id) }
        _ = try? await access.pruneBookmarks(keeping: keep)
    }

    // MARK: Activity

    func refreshActivity() async {
        let latest = await activityStore.recent()
        if latest != activity { activity = latest }
    }

    func clearActivity() async {
        await activityStore.clear()
        await refreshActivity()
    }

    private func startActivityPump() {
        guard activityPump == nil else { return }
        activityPump = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard let self else { return }
                await self.refreshActivity()
            }
        }
    }

    func revealInFinder(_ entry: ActivityEntry) {
        guard let destinationID = entry.destinationID,
              let fileName = entry.resolvableFileName else { return }
        let access = self.access
        Task {
            do {
                let url = try await access.withAccess(for: destinationID) { folder in
                    folder.appendingPathComponent(fileName, isDirectory: false)
                }
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } catch {
                self.presentedError = PresentedError(
                    title: "Cannot reveal file",
                    message: "The destination folder is no longer authorized.",
                    recovery: "Re-authorize the destination in Settings."
                )
            }
        }
    }

    // MARK: Import and export

    func exportRules() {
        guard let url = FolderPicker.saveJSONFile(
            title: "Export rules",
            message: "The file contains predicates, enabled state, order, and destination names. It never contains folder permissions or activity.",
            defaultName: "AutoSort-Rules.json"
        ) else { return }

        let book = RuleBook(rules: rules, watchedFolder: watchedFolder)
        let document = RuleBookConversion.export(book, at: Date())
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(document)
            try data.write(to: url, options: [.atomic])
        } catch {
            presentedError = PresentedError(
                title: "Export failed",
                message: error.localizedDescription,
                recovery: "Try a different location."
            )
        }
    }

    func beginImport() {
        guard let url = FolderPicker.chooseJSONFile(
            title: "Import rules",
            message: "Choose a rules file exported from AutoSort.",
            prompt: "Preview"
        ) else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let document = try decoder.decode(ExportedRuleBook.self, from: data)
            let plan = try RuleImportPlanner.plan(document)
            pendingImport = PendingImport(plan: plan)
        } catch let error as RuleImportError {
            presentedError = PresentedError(title: "Import rejected", message: error.message)
        } catch {
            presentedError = PresentedError(
                title: "Import rejected",
                message: "This file could not be read as an AutoSort rules file. Nothing was changed."
            )
        }
    }

    func authorizeImportDestination(label: String) async {
        guard let url = FolderPicker.chooseDirectory(
            title: "Choose the folder for “\(label)”",
            message: "Imported rules stay disabled until their destination is authorized.",
            prompt: "Use Folder"
        ) else { return }

        let reference = FolderReference(labeling: url)
        do {
            try await access.register(url: url, for: reference.id)
            pendingImport?.authorizedDestinations[label] = reference
        } catch let error as FolderAccessError {
            presentedError = PresentedError(error)
        } catch {
            presentedError = PresentedError(
                title: "Folder access",
                message: "AutoSort could not store permission for that folder."
            )
        }
    }

    func cancelImport() {
        pendingImport = nil
    }

    func commitImport() async {
        guard let pending = pendingImport else { return }
        var imported: [Rule] = []
        var skipped = 0

        for candidate in pending.plan.candidates {
            guard let destination = pending.authorizedDestinations[candidate.destinationLabel] else {
                skipped += 1
                continue
            }
            imported.append(
                Rule(
                    id: candidate.id,
                    isEnabled: candidate.intendedEnabled,
                    source: candidate.source,
                    fileType: candidate.fileType,
                    filenameGlob: candidate.filenameGlob,
                    destination: destination
                )
            )
        }

        rules.append(contentsOf: imported)
        pendingImport = nil
        await persistRules()

        if skipped > 0 {
            presentedError = PresentedError(
                title: "Some rules were not imported",
                message: "\(skipped) rule(s) were skipped because their destination was not authorized. The rest were added.",
                recovery: "Import the file again and authorize every destination to keep them."
            )
        }
    }
}

// MARK: - RoutingEnvironment

extension AppModel: RoutingEnvironment {
    func currentRules() async -> [Rule] { rules }

    func watchedFolderURL() async -> URL? { monitoredRootURL }

    func withDestinationURL<T: Sendable>(
        for id: UUID,
        _ body: @Sendable (URL) throws -> T
    ) async throws -> T {
        try await access.withAccess(for: id, body)
    }

    func isPaused() async -> Bool { isPaused }
}
