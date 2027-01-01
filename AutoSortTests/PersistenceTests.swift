import XCTest
@testable import AutoSortCore

final class PersistenceTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = uniqueTemporaryDirectory("autosort-persistence")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func store() -> VersionedJSONStore<RuleBook> {
        VersionedJSONStore(fileURL: directory.appendingPathComponent("rules.json"))
    }

    func testMissingFileLoadsAsNil() throws {
        XCTAssertNil(try store().load())
    }

    func testSaveAndLoadRoundTripPreservesRulesAndWatchedFolder() throws {
        let folder = FolderReference(displayLabel: "Downloads")
        let destination = FolderReference(displayLabel: "Documents/Reading")
        let book = RuleBook(
            rules: [
                Rule(
                    isEnabled: true,
                    source: .specific(.safari),
                    fileType: .fileExtension("pdf"),
                    filenameGlob: "invoice-*.pdf",
                    destination: destination
                ),
                Rule(isEnabled: false, source: .anyApp, fileType: .uniformType(identifier: "public.image"), destination: destination)
            ],
            watchedFolder: folder
        )

        let backingStore = store()
        try backingStore.save(book)
        let loaded = try backingStore.load()

        XCTAssertEqual(loaded, book)
    }

    func testSavedDocumentContainsSchemaVersion() throws {
        let backingStore = store()
        try backingStore.save(RuleBook(rules: []))
        let contents = try String(contentsOf: backingStore.fileURL, encoding: .utf8)
        XCTAssertTrue(contents.contains("\"schemaVersion\" : 1"))
    }

    func testCorruptDocumentIsReportedAndPreserved() throws {
        let fileURL = directory.appendingPathComponent("rules.json")
        let corrupt = "{ this is not JSON"
        try corrupt.write(to: fileURL, atomically: true, encoding: .utf8)

        XCTAssertThrowsError(try store().load()) { error in
            guard case .corruptDocument(let fileName, let backup, _) = error as? PersistenceError else {
                return XCTFail("Expected corruptDocument, got \(error)")
            }
            XCTAssertEqual(fileName, "rules.json")
            XCTAssertNotNil(backup)
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertEqual(try String(contentsOf: fileURL, encoding: .utf8), corrupt, "The original must be left untouched")

        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertTrue(names.contains { $0.hasPrefix("rules.corrupt-") }, "A recovery copy should be written: \(names)")
    }

    func testUnsupportedSchemaVersionIsRejected() throws {
        let fileURL = directory.appendingPathComponent("rules.json")
        try #"{"schemaVersion": 99, "rules": []}"#.write(to: fileURL, atomically: true, encoding: .utf8)

        XCTAssertThrowsError(try store().load()) { error in
            XCTAssertEqual(error as? PersistenceError, .unsupportedSchemaVersion(found: 99, supported: 1))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path), "The newer file must not be deleted")
    }

    func testBookmarkStoreKeepsPermissionsSeparateFromRules() async throws {
        let bookmarkURL = directory.appendingPathComponent("bookmarks.json")
        let bookmarkStore = BookmarkStore(store: VersionedJSONStore(fileURL: bookmarkURL))
        let id = UUID()
        try await bookmarkStore.setBookmark(Data([1, 2, 3]), for: id)

        XCTAssertFalse(
            FileManager.default.fileExists(atPath: directory.appendingPathComponent("rules.json").path),
            "Writing a bookmark must not create or touch the rules document"
        )

        let reloaded = BookmarkStore(store: VersionedJSONStore(fileURL: bookmarkURL))
        let value = await reloaded.bookmark(for: id)
        XCTAssertEqual(value, Data([1, 2, 3]))

        let removed = try await reloaded.prune(keeping: [])
        XCTAssertEqual(removed, [id])
        let afterPrune = await reloaded.bookmark(for: id)
        XCTAssertNil(afterPrune)
    }

    func testActivityStoreKeepsNewestFirstAndCapsLength() async throws {
        let url = directory.appendingPathComponent("activity.json")
        let activityStore = ActivityStore(store: VersionedJSONStore(fileURL: url), limit: 5)

        for index in 0..<8 {
            let entry = ActivityEntry(
                timestamp: Date(timeIntervalSince1970: TimeInterval(index)),
                fileName: "file-\(index).pdf",
                source: .unknown,
                outcome: .moved(finalFileName: "file-\(index).pdf")
            )
            await activityStore.record(entry)
        }

        let recent = await activityStore.recent()
        XCTAssertEqual(recent.count, 5)
        XCTAssertEqual(recent.first?.fileName, "file-7.pdf")
        XCTAssertEqual(recent.last?.fileName, "file-3.pdf")

        let reloaded = ActivityStore(store: VersionedJSONStore(fileURL: url), limit: 5)
        let reloadedEntries = await reloaded.recent()
        XCTAssertEqual(reloadedEntries.count, 5)
        XCTAssertEqual(reloadedEntries.first?.fileName, "file-7.pdf")

        await activityStore.clear()
        let afterClear = await activityStore.recent()
        XCTAssertTrue(afterClear.isEmpty)
    }

    func testActivityEntriesNeverStoreAbsolutePaths() async throws {
        let url = directory.appendingPathComponent("activity.json")
        let activityStore = ActivityStore(store: VersionedJSONStore(fileURL: url))
        await activityStore.record(
            ActivityEntry(
                timestamp: Date(timeIntervalSince1970: 10),
                fileName: "receipt.pdf",
                source: .application(.safari),
                ruleID: UUID(),
                ruleSummary: "Safari · .pdf",
                destinationID: UUID(),
                destinationLabel: "Documents/Reading",
                finalFileName: "receipt.pdf",
                outcome: .moved(finalFileName: "receipt.pdf")
            )
        )
        let contents = try String(contentsOf: url, encoding: .utf8)
        XCTAssertFalse(contents.contains("/Users/"))
        XCTAssertFalse(contents.contains("/tmp/"))
    }
}
