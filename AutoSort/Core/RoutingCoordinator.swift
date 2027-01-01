import Foundation

/// Serialises readiness tracking, rule evaluation, and moves.
///
/// One actor owns every decision so two candidate tasks can never race for the
/// same file or the same destination name. The actual `rename` still happens
/// under `RENAME_EXCL`, so an external process cannot race it either.
public actor RoutingCoordinator {
    public struct Configuration: Sendable {
        /// "Observe unchanged size and modification time three times."
        public var readinessSampleCount: Int
        /// Seconds between readiness observations.
        public var readinessInterval: TimeInterval
        /// Upper bound on samples for one candidate, so a file that never stops
        /// growing is eventually abandoned instead of polled forever.
        public var maximumSamplesPerCandidate: Int

        public init(
            readinessSampleCount: Int = 3,
            readinessInterval: TimeInterval = 1,
            maximumSamplesPerCandidate: Int = 120
        ) {
            self.readinessSampleCount = max(1, readinessSampleCount)
            self.readinessInterval = readinessInterval
            self.maximumSamplesPerCandidate = max(self.readinessSampleCount, maximumSamplesPerCandidate)
        }
    }

    public enum Status: Equatable, Sendable {
        case idle
        case monitoring
        case paused
        case rootUnavailable
    }

    private let environment: any RoutingEnvironment
    private let inspector: FileInspector
    private let originReader: QuarantineOriginReader
    private let mover: any FileMoving
    private let activity: any ActivityRecording
    private let clock: any RoutingClock
    private let matcher: RuleMatcher
    private let configuration: Configuration

    /// Identities already accounted for during this monitoring session. Files in
    /// this set are never routed again, which is what makes coalesced, repeated,
    /// and replayed events harmless.
    private var sessionIdentities: Set<FileIdentity> = []
    /// Identities of temporary download files that appeared *after* monitoring
    /// started. Baseline temporaries are deliberately left out so an old partial
    /// download can never become eligible.
    private var sessionTemporaryIdentities: Set<FileIdentity> = []
    private var activeCandidateIdentities: Set<FileIdentity> = []
    private var candidateTasks: [FileIdentity: Task<Void, Never>] = [:]
    private var isPaused = false
    private var status: Status = .idle
    private var currentRoot: URL?

    public init(
        environment: any RoutingEnvironment,
        inspector: FileInspector = FileInspector(),
        originReader: QuarantineOriginReader = QuarantineOriginReader(),
        mover: any FileMoving = ExclusiveFileMover(),
        activity: any ActivityRecording,
        clock: any RoutingClock = SystemRoutingClock(),
        configuration: Configuration = Configuration()
    ) {
        self.environment = environment
        self.inspector = inspector
        self.originReader = originReader
        self.mover = mover
        self.activity = activity
        self.clock = clock
        self.matcher = RuleMatcher()
        self.configuration = configuration
    }

    public func currentStatus() -> Status { status }

    public func pendingCandidateCount() -> Int { candidateTasks.count }

    /// Records everything currently in the folder as pre-existing, so only files
    /// that arrive afterwards are ever considered.
    @discardableResult
    public func establishBaseline(at root: URL) throws -> Int {
        cancelAllCandidates()
        sessionIdentities.removeAll()
        sessionTemporaryIdentities.removeAll()
        currentRoot = root

        let entries = try inspector.topLevelEntries(in: root)
        for url in entries {
            guard let identity = try? inspector.identity(at: url) else { continue }
            sessionIdentities.insert(identity)
        }
        status = isPaused ? .paused : .monitoring
        return sessionIdentities.count
    }

    public func setMonitoring() {
        status = isPaused ? .paused : .monitoring
    }

    public func markRootUnavailable() {
        status = .rootUnavailable
        cancelAllCandidates()
    }

    /// Reacts to a watcher batch. Always re-reads the folder rather than trusting
    /// the event payload, because FSEvents coalesces and can drop events.
    public func handle(_ change: FolderChange) async {
        if change.rootUnavailable {
            markRootUnavailable()
            return
        }
        guard let root = currentRoot else { return }
        guard !isPaused else { return }
        await reconcile(root: root)
    }

    /// Recovery entry point for wake-from-sleep and explicit rescans.
    public func requestRescan() async {
        guard let root = currentRoot, !isPaused else { return }
        if !FileManager.default.fileExists(atPath: root.path) {
            markRootUnavailable()
            return
        }
        await reconcile(root: root)
    }

    public func pause() {
        isPaused = true
        status = .paused
        cancelAllCandidates()
    }

    /// Resuming establishes a fresh baseline: files that arrived while paused are
    /// not backfilled, matching the documented behaviour.
    public func resume() async {
        isPaused = false
        status = currentRoot == nil ? .idle : .monitoring
        if let root = currentRoot {
            _ = try? establishBaseline(at: root)
        }
    }

    public func shutdown() {
        isPaused = true
        status = .idle
        cancelAllCandidates()
        currentRoot = nil
    }

    private func cancelAllCandidates() {
        for (_, task) in candidateTasks { task.cancel() }
        candidateTasks.removeAll()
        activeCandidateIdentities.removeAll()
    }

    private func reconcile(root: URL) async {
        let entries: [URL]
        do {
            entries = try inspector.topLevelEntries(in: root)
        } catch {
            if !FileManager.default.fileExists(atPath: root.path) {
                markRootUnavailable()
            }
            return
        }

        for url in entries {
            guard let identity = try? inspector.identity(at: url) else { continue }
            let name = url.lastPathComponent
            let isTemporary = TemporaryDownload.isTemporaryDownloadName(name)

            if !sessionIdentities.contains(identity) {
                sessionIdentities.insert(identity)
                if isTemporary {
                    sessionTemporaryIdentities.insert(identity)
                    continue
                }
                startCandidate(at: url, identity: identity)
                continue
            }

            // A temporary download from this session finished: the same file
            // identity now carries a final name.
            if sessionTemporaryIdentities.contains(identity), !isTemporary {
                sessionTemporaryIdentities.remove(identity)
                startCandidate(at: url, identity: identity)
            }
        }
    }

    private func startCandidate(at url: URL, identity: FileIdentity) {
        guard !activeCandidateIdentities.contains(identity) else { return }
        guard !candidateTasks.keys.contains(identity) else { return }
        activeCandidateIdentities.insert(identity)
        let task = Task { [weak self] in
            guard let self else { return }
            await self.runCandidate(at: url, identity: identity)
        }
        candidateTasks[identity] = task
    }

    private func runCandidate(at url: URL, identity: FileIdentity) async {
        defer {
            candidateTasks.removeValue(forKey: identity)
            activeCandidateIdentities.remove(identity)
        }

        var tracker = ReadinessTracker(requiredObservations: configuration.readinessSampleCount)

        for sampleIndex in 0..<configuration.maximumSamplesPerCandidate {
            if Task.isCancelled { return }
            if isPaused { return }

            guard (try? inspector.identity(at: url)) == identity else { return }
            let source = (try? originReader.source(at: url)) ?? .unknown
            guard let snapshot = try? inspector.snapshot(at: url, source: source) else { return }
            guard snapshot.isEligibleForRouting else { return }

            if tracker.observe(size: snapshot.size, modifiedAt: snapshot.modifiedAt) {
                await route(snapshot)
                return
            }

            if sampleIndex == configuration.maximumSamplesPerCandidate - 1 { return }
            do {
                try await clock.sleep(seconds: configuration.readinessInterval)
            } catch {
                return
            }
        }
    }

    private func route(_ snapshot: FileSnapshot) async {
        guard !isPaused else { return }
        guard await environment.isPaused() == false else { return }
        guard let root = await environment.watchedFolderURL() else { return }

        // Re-read source metadata immediately before matching, as required.
        let freshSource = (try? originReader.source(at: snapshot.url)) ?? .unknown
        var refreshed = snapshot
        refreshed.source = freshSource
        let evaluated = refreshed

        let rules = await environment.currentRules()
        let decision = matcher.decide(for: evaluated, rules: rules)
        let timestamp = clock.now

        switch decision {
        case .leaveInPlace(let reason):
            await record(
                evaluated,
                timestamp: timestamp,
                ruleID: nil,
                ruleSummary: nil,
                destination: nil,
                outcome: .leftInPlace(reason: reason)
            )

        case .move(let ruleID, let ruleSummary, let destination):
            let mover = self.mover
            do {
                let result = try await environment.withDestinationURL(for: destination.id) { destinationURL in
                    try mover.move(
                        snapshot: evaluated,
                        into: destinationURL,
                        watchedFolder: root,
                        now: timestamp
                    )
                }
                await record(
                    evaluated,
                    timestamp: timestamp,
                    ruleID: ruleID,
                    ruleSummary: ruleSummary,
                    destination: destination,
                    finalFileName: result.finalName,
                    outcome: .moved(finalFileName: result.finalName)
                )
            } catch let failure as MoveFailure {
                await record(
                    evaluated,
                    timestamp: timestamp,
                    ruleID: ruleID,
                    ruleSummary: ruleSummary,
                    destination: destination,
                    outcome: .failed(failure)
                )
            } catch let accessError as FolderAccessError {
                await record(
                    evaluated,
                    timestamp: timestamp,
                    ruleID: ruleID,
                    ruleSummary: ruleSummary,
                    destination: destination,
                    outcome: .failed(.destinationUnavailable)
                )
                _ = accessError
            } catch {
                await record(
                    evaluated,
                    timestamp: timestamp,
                    ruleID: ruleID,
                    ruleSummary: ruleSummary,
                    destination: destination,
                    outcome: .failed(.filesystem(code: EIO, message: error.localizedDescription))
                )
            }
        }
    }

    private func record(
        _ snapshot: FileSnapshot,
        timestamp: Date,
        ruleID: UUID?,
        ruleSummary: String?,
        destination: FolderReference?,
        finalFileName: String? = nil,
        outcome: ActivityOutcome
    ) async {
        let entry = ActivityEntry(
            timestamp: timestamp,
            fileName: snapshot.fileName,
            source: snapshot.source,
            ruleID: ruleID,
            ruleSummary: ruleSummary,
            destinationID: destination?.id,
            destinationLabel: destination?.displayLabel,
            finalFileName: finalFileName,
            outcome: outcome
        )
        await activity.record(entry)
    }
}
