import Foundation

public struct BookmarkLog: VersionedDocument, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    /// Keyed by folder-reference identifier. Values are app-scoped bookmark blobs.
    public var bookmarks: [String: Data]

    public init(schemaVersion: Int = BookmarkLog.currentSchemaVersion, bookmarks: [String: Data] = [:]) {
        self.schemaVersion = schemaVersion
        self.bookmarks = bookmarks
    }
}

/// Stores security-scoped bookmarks outside the rules document so that exporting
/// or sharing rules can never leak a permission token.
public actor BookmarkStore {
    private let store: VersionedJSONStore<BookmarkLog>
    private var bookmarks: [UUID: Data]?
    private var loadFailure: PersistenceError?

    public init(store: VersionedJSONStore<BookmarkLog>) {
        self.store = store
    }

    private func loaded() -> [UUID: Data] {
        if let bookmarks { return bookmarks }
        do {
            let log = try store.load() ?? BookmarkLog()
            var decoded: [UUID: Data] = [:]
            for (key, value) in log.bookmarks {
                guard let id = UUID(uuidString: key) else { continue }
                decoded[id] = value
            }
            bookmarks = decoded
            return decoded
        } catch let error as PersistenceError {
            loadFailure = error
            bookmarks = [:]
            return [:]
        } catch {
            loadFailure = .readFailed(fileName: store.fileName, detail: error.localizedDescription)
            bookmarks = [:]
            return [:]
        }
    }

    public func bookmark(for id: UUID) -> Data? {
        loaded()[id]
    }

    public func setBookmark(_ data: Data?, for id: UUID) throws {
        var current = loaded()
        current[id] = data
        bookmarks = current
        try persist(current)
    }

    /// Drops bookmarks for folders no rule refers to any more.
    @discardableResult
    public func prune(keeping identifiers: Set<UUID>) throws -> [UUID] {
        var current = loaded()
        let removed = current.keys.filter { !identifiers.contains($0) }
        guard !removed.isEmpty else { return [] }
        for id in removed { current.removeValue(forKey: id) }
        bookmarks = current
        try persist(current)
        return removed
    }

    public func allIdentifiers() -> Set<UUID> {
        Set(loaded().keys)
    }

    public var persistedLoadError: PersistenceError? { loadFailure }

    private func persist(_ values: [UUID: Data]) throws {
        var encoded: [String: Data] = [:]
        for (id, data) in values { encoded[id.uuidString] = data }
        try store.save(BookmarkLog(bookmarks: encoded))
    }
}
