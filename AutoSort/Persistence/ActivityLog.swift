import Foundation

public struct ActivityLog: VersionedDocument, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var entries: [ActivityEntry]

    public init(schemaVersion: Int = ActivityLog.currentSchemaVersion, entries: [ActivityEntry] = []) {
        self.schemaVersion = schemaVersion
        self.entries = entries
    }
}

/// The recent-activity log, newest first, capped so the file stays small.
public actor ActivityStore: ActivityRecording {
    public static let defaultLimit = 50

    private let store: VersionedJSONStore<ActivityLog>
    private let limit: Int
    private var cached: [ActivityEntry]
    private var didLoad = false
    private var lastLoadError: PersistenceError?

    public init(store: VersionedJSONStore<ActivityLog>, limit: Int = ActivityStore.defaultLimit) {
        self.store = store
        self.limit = max(1, limit)
        self.cached = []
    }

    public func load() throws {
        cached = try store.load()?.entries ?? []
        didLoad = true
    }

    public func record(_ entry: ActivityEntry) {
        ensureLoaded()
        cached.insert(entry, at: 0)
        if cached.count > limit {
            cached.removeLast(cached.count - limit)
        }
        persist()
    }

    public func recent(limit requested: Int? = nil) -> [ActivityEntry] {
        ensureLoaded()
        guard let requested else { return cached }
        return Array(cached.prefix(max(0, requested)))
    }

    public func clear() {
        cached.removeAll()
        didLoad = true
        persist()
    }

    public var loadError: PersistenceError? { lastLoadError }

    private func ensureLoaded() {
        guard !didLoad else { return }
        didLoad = true
        do {
            cached = try store.load()?.entries ?? []
        } catch let error as PersistenceError {
            lastLoadError = error
            cached = []
        } catch {
            lastLoadError = .readFailed(fileName: store.fileName, detail: error.localizedDescription)
            cached = []
        }
    }

    private func persist() {
        do {
            try store.save(ActivityLog(entries: cached))
        } catch let error as PersistenceError {
            lastLoadError = error
        } catch {
            lastLoadError = .writeFailed(fileName: store.fileName, detail: error.localizedDescription)
        }
    }
}
