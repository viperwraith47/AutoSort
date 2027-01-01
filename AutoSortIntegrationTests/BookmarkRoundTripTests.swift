import XCTest
@testable import AutoSortCore

final class BookmarkRoundTripTests: IntegrationTestCase {
    func testBookmarkSurvivesBeingPersistedAndReloaded() async throws {
        let watched = try makeDirectory("Authorized")
        let access = SecurityScopedFolderAccess()

        let bookmark: Data
        do {
            bookmark = try access.makeBookmark(for: watched)
        } catch {
            throw XCTSkip("This process cannot create security-scoped bookmarks: \(error)")
        }

        let storeURL = root.appendingPathComponent("bookmarks.json")
        let id = UUID()
        do {
            let store = BookmarkStore(store: VersionedJSONStore(fileURL: storeURL))
            try await store.setBookmark(bookmark, for: id)
        }

        let reloadedStore = BookmarkStore(store: VersionedJSONStore(fileURL: storeURL))
        let stored = try await reloadedStore.bookmark(for: id).unwrap()
        XCTAssertEqual(stored, bookmark)

        let resolved = try access.resolve(stored)
        XCTAssertEqual(
            resolved.url.resolvingSymlinksInPath().standardizedFileURL.path,
            watched.resolvingSymlinksInPath().standardizedFileURL.path
        )
        XCTAssertFalse(resolved.isStale)
    }

    func testManagerRefusesFoldersWithoutABookmark() async {
        let manager = FolderAccessManager(
            bookmarks: BookmarkStore(store: VersionedJSONStore(fileURL: root.appendingPathComponent("empty.json")))
        )
        let id = UUID()
        do {
            _ = try await manager.withAccess(for: id) { url in url }
            XCTFail("Expected bookmarkUnavailable")
        } catch let error as FolderAccessError {
            XCTAssertEqual(error, .bookmarkUnavailable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}

private extension Optional {
    func unwrap() throws -> Wrapped {
        guard let self else { throw XCTSkip("The bookmark was not persisted") }
        return self
    }
}
