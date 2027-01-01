import Foundation

public struct ResolvedBookmark: Sendable, Equatable {
    public let url: URL
    public let isStale: Bool

    public init(url: URL, isStale: Bool) {
        self.url = url
        self.isStale = isStale
    }
}

public enum FolderAccessError: Error, Equatable, Sendable {
    case bookmarkUnavailable
    case bookmarkUnreadable
    case folderMissing

    public var message: String {
        switch self {
        case .bookmarkUnavailable:
            return "No stored permission for this folder."
        case .bookmarkUnreadable:
            return "The stored permission for this folder could not be read."
        case .folderMissing:
            return "The folder is missing or was moved."
        }
    }
}

public protocol FolderAccessing: Sendable {
    func makeBookmark(for url: URL) throws -> Data
    func resolve(_ data: Data) throws -> ResolvedBookmark
    func startAccessing(_ url: URL) -> Bool
    func stopAccessing(_ url: URL)
}

/// App-scoped security bookmarks, created only from URLs the user picked in a
/// system panel. A stored display path is never treated as authorization.
public struct SecurityScopedFolderAccess: FolderAccessing {
    public init() {}

    public func makeBookmark(for url: URL) throws -> Data {
        do {
            return try url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch {
            throw FolderAccessError.bookmarkUnreadable
        }
    }

    public func resolve(_ data: Data) throws -> ResolvedBookmark {
        var isStale = false
        do {
            let url = try URL(
                resolvingBookmarkData: data,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            return ResolvedBookmark(url: url, isStale: isStale)
        } catch {
            throw FolderAccessError.bookmarkUnreadable
        }
    }

    public func startAccessing(_ url: URL) -> Bool {
        url.startAccessingSecurityScopedResource()
    }

    public func stopAccessing(_ url: URL) {
        url.stopAccessingSecurityScopedResource()
    }
}

/// Owns the bookmark lifecycle: creating, resolving, refreshing when stale, and
/// balancing every successful `startAccessingSecurityScopedResource()`.
public actor FolderAccessManager {
    private let bookmarks: BookmarkStore
    private let access: any FolderAccessing
    /// Folders whose security scope is held open for a whole monitoring session.
    private var heldScopes: [UUID: (url: URL, didStart: Bool)] = [:]

    public init(bookmarks: BookmarkStore, access: any FolderAccessing = SecurityScopedFolderAccess()) {
        self.bookmarks = bookmarks
        self.access = access
    }

    /// Must be called with a URL that came straight from a user selection.
    public func register(url: URL, for id: UUID) async throws {
        let data = try access.makeBookmark(for: url)
        try await bookmarks.setBookmark(data, for: id)
    }

    public func revoke(_ id: UUID) async throws {
        try await bookmarks.setBookmark(nil, for: id)
    }

    public func hasBookmark(for id: UUID) async -> Bool {
        await bookmarks.bookmark(for: id) != nil
    }

    /// Resolves a folder without starting access.
    public func resolvedURL(for id: UUID) async throws -> URL {
        guard let data = await bookmarks.bookmark(for: id) else {
            throw FolderAccessError.bookmarkUnavailable
        }
        let resolved = try access.resolve(data)
        guard FileManager.default.fileExists(atPath: resolved.url.path) else {
            throw FolderAccessError.folderMissing
        }
        return resolved.url
    }

    /// Runs `body` with access held, and always releases it.
    public func withAccess<T: Sendable>(
        for id: UUID,
        _ body: @Sendable (URL) throws -> T
    ) async throws -> T {
        guard let data = await bookmarks.bookmark(for: id) else {
            throw FolderAccessError.bookmarkUnavailable
        }
        let resolved = try access.resolve(data)
        guard FileManager.default.fileExists(atPath: resolved.url.path) else {
            throw FolderAccessError.folderMissing
        }

        let didStart = access.startAccessing(resolved.url)
        defer {
            if didStart { access.stopAccessing(resolved.url) }
        }

        if resolved.isStale, let refreshed = try? access.makeBookmark(for: resolved.url) {
            try? await bookmarks.setBookmark(refreshed, for: id)
        }

        return try body(resolved.url)
    }

    @discardableResult
    public func pruneBookmarks(keeping identifiers: Set<UUID>) async throws -> [UUID] {
        try await bookmarks.prune(keeping: identifiers)
    }

    /// Starts access and keeps it, for a folder that must stay reachable for as
    /// long as monitoring runs.
    public func beginAccess(for id: UUID) async throws -> URL {
        if let held = heldScopes[id] { return held.url }
        guard let data = await bookmarks.bookmark(for: id) else {
            throw FolderAccessError.bookmarkUnavailable
        }
        let resolved = try access.resolve(data)
        guard FileManager.default.fileExists(atPath: resolved.url.path) else {
            throw FolderAccessError.folderMissing
        }
        let didStart = access.startAccessing(resolved.url)
        heldScopes[id] = (resolved.url, didStart)
        if resolved.isStale, let refreshed = try? access.makeBookmark(for: resolved.url) {
            try? await bookmarks.setBookmark(refreshed, for: id)
        }
        return resolved.url
    }

    /// Releases a scope started by `beginAccess`. Safe to call more than once.
    public func endAccess(for id: UUID) {
        guard let held = heldScopes.removeValue(forKey: id) else { return }
        if held.didStart { access.stopAccessing(held.url) }
    }

    public func endAllAccess() {
        for id in heldScopes.keys { endAccess(for: id) }
    }
}
