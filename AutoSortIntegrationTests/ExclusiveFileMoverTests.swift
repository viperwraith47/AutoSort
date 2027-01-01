import XCTest
@testable import AutoSortCore

final class ExclusiveFileMoverTests: IntegrationTestCase {
    private let inspector = FileInspector()
    private let mover = ExclusiveFileMover()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func snapshot(_ url: URL) throws -> FileSnapshot {
        try inspector.snapshot(at: url, source: .unknown)
    }

    func testSameVolumeMovePreservesContents() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let source = watched.appendingPathComponent("report.pdf")
        try writeFile(source, contents: "hello world")

        let result = try mover.move(
            snapshot: try snapshot(source),
            into: destination,
            watchedFolder: watched,
            now: now
        )

        XCTAssertEqual(result.finalName, "report.pdf")
        XCTAssertEqual(result.finalURL, destination.appendingPathComponent("report.pdf"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
        XCTAssertEqual(
            try String(contentsOf: result.finalURL, encoding: .utf8),
            "hello world"
        )
    }

    func testMovePreservesQuarantineMetadata() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let source = watched.appendingPathComponent("download.dmg")
        try writeFile(source)

        let payload = "0083;5f5b7c00;Safari;ABCD-1234"
        guard QuarantineAttribute.set(payload, on: source) else {
            throw XCTSkip("This environment does not allow setting com.apple.quarantine")
        }

        let result = try mover.move(
            snapshot: try snapshot(source),
            into: destination,
            watchedFolder: watched,
            now: now
        )
        XCTAssertEqual(QuarantineAttribute.read(from: result.finalURL), payload)
    }

    func testCollisionRenamesInsteadOfOverwriting() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let existing = destination.appendingPathComponent("report.pdf")
        try writeFile(existing, contents: "already here")

        let source = watched.appendingPathComponent("report.pdf")
        try writeFile(source, contents: "new file")

        let result = try mover.move(
            snapshot: try snapshot(source),
            into: destination,
            watchedFolder: watched,
            now: now
        )

        XCTAssertEqual(try String(contentsOf: existing, encoding: .utf8), "already here", "Existing file must never be overwritten")
        let stamp = MoveNaming.timestampSuffix(for: now)
        XCTAssertEqual(result.finalName, "report-\(stamp).pdf")
        XCTAssertEqual(try String(contentsOf: result.finalURL, encoding: .utf8), "new file")
        XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
    }

    func testRepeatedCollisionsAddNumericSuffix() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let stamp = MoveNaming.timestampSuffix(for: now)
        try writeFile(destination.appendingPathComponent("report.pdf"), contents: "first")
        try writeFile(destination.appendingPathComponent("report-\(stamp).pdf"), contents: "second")

        let source = watched.appendingPathComponent("report.pdf")
        try writeFile(source, contents: "third")

        let result = try mover.move(
            snapshot: try snapshot(source),
            into: destination,
            watchedFolder: watched,
            now: now
        )

        XCTAssertEqual(result.finalName, "report-\(stamp)-2.pdf")
        XCTAssertEqual(try String(contentsOf: destination.appendingPathComponent("report.pdf"), encoding: .utf8), "first")
        XCTAssertEqual(try String(contentsOf: destination.appendingPathComponent("report-\(stamp).pdf"), encoding: .utf8), "second")
        XCTAssertEqual(try String(contentsOf: result.finalURL, encoding: .utf8), "third")
    }

    func testDestinationCreatedImmediatelyBeforeMoveIsNotOverwritten() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let source = watched.appendingPathComponent("race.pdf")
        try writeFile(source, contents: "source bytes")
        let snapshot = try snapshot(source)

        // Another process wins the race between the readiness check and the move.
        let competing = destination.appendingPathComponent("race.pdf")
        try writeFile(competing, contents: "competitor bytes")

        let result = try mover.move(snapshot: snapshot, into: destination, watchedFolder: watched, now: now)

        XCTAssertEqual(try String(contentsOf: competing, encoding: .utf8), "competitor bytes")
        XCTAssertNotEqual(result.finalURL, competing)
        XCTAssertEqual(try String(contentsOf: result.finalURL, encoding: .utf8), "source bytes")
    }

    func testDestinationInsideWatchedFolderIsRejected() throws {
        let watched = try makeDirectory("Downloads")
        let nested = try makeDirectory("Downloads/Sorted")
        let source = watched.appendingPathComponent("a.pdf")
        try writeFile(source)

        XCTAssertThrowsError(
            try mover.move(snapshot: try snapshot(source), into: nested, watchedFolder: watched, now: now)
        ) { error in
            XCTAssertEqual(error as? MoveFailure, .destinationInsideWatchedFolder)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path), "A rejected move must leave the source intact")
    }

    func testDestinationEqualToWatchedFolderIsRejected() throws {
        let watched = try makeDirectory("Downloads")
        let source = watched.appendingPathComponent("a.pdf")
        try writeFile(source)

        XCTAssertThrowsError(
            try mover.move(snapshot: try snapshot(source), into: watched, watchedFolder: watched, now: now)
        ) { error in
            XCTAssertEqual(error as? MoveFailure, .destinationIsWatchedFolder)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }

    func testDestinationThatIsARegularFileIsRejected() throws {
        let watched = try makeDirectory("Downloads")
        let notAFolder = try makeDirectory("Documents").appendingPathComponent("file.txt")
        try writeFile(notAFolder)
        let source = watched.appendingPathComponent("a.pdf")
        try writeFile(source)

        XCTAssertThrowsError(
            try mover.move(snapshot: try snapshot(source), into: notAFolder, watchedFolder: watched, now: now)
        ) { error in
            XCTAssertEqual(error as? MoveFailure, .destinationIsNotADirectory)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }

    func testReplacedSourceIsRejectedAsChanged() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let source = watched.appendingPathComponent("a.pdf")
        try writeFile(source, contents: "original")
        let snapshot = try snapshot(source)

        let replacement = watched.appendingPathComponent("replacement")
        try writeFile(replacement, contents: "different file")
        try FileManager.default.removeItem(at: source)
        try FileManager.default.moveItem(at: replacement, to: source)

        XCTAssertThrowsError(
            try mover.move(snapshot: snapshot, into: destination, watchedFolder: watched, now: now)
        ) { error in
            XCTAssertEqual(error as? MoveFailure, .sourceChanged)
        }
        XCTAssertEqual(try String(contentsOf: source, encoding: .utf8), "different file")
    }

    func testMissingSourceIsReportedAsMissing() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let source = watched.appendingPathComponent("a.pdf")
        try writeFile(source)
        let snapshot = try snapshot(source)
        try FileManager.default.removeItem(at: source)

        XCTAssertThrowsError(
            try mover.move(snapshot: snapshot, into: destination, watchedFolder: watched, now: now)
        ) { error in
            XCTAssertEqual(error as? MoveFailure, .sourceMissing)
        }
    }
}
