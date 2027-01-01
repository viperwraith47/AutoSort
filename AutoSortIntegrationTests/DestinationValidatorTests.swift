import XCTest
@testable import AutoSortCore

final class DestinationValidatorTests: IntegrationTestCase {
    private let validator = DestinationValidator()

    func testSiblingDirectoryIsAccepted() throws {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        XCTAssertNoThrow(try validator.validate(destination: destination, watchedFolder: watched))
    }

    func testMissingDestinationIsRejected() throws {
        let watched = try makeDirectory("Downloads")
        let missing = root.appendingPathComponent("DoesNotExist", isDirectory: true)
        XCTAssertThrowsError(try validator.validate(destination: missing, watchedFolder: watched)) { error in
            XCTAssertEqual(error as? MoveFailure, .destinationUnavailable)
        }
    }

    func testSymlinkPointingInsideWatchedFolderIsRejected() throws {
        let watched = try makeDirectory("Downloads")
        let nested = try makeDirectory("Downloads/Sorted")
        let shortcuts = try makeDirectory("Shortcuts")
        let link = shortcuts.appendingPathComponent("Sorted", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: nested)

        XCTAssertThrowsError(try validator.validate(destination: link, watchedFolder: watched)) { error in
            XCTAssertEqual(error as? MoveFailure, .destinationInsideWatchedFolder)
        }
    }

    func testIsDescendantDetectsOnlyRealDescendants() {
        XCTAssertTrue(DestinationValidator.isDescendant("/a/b/c", of: "/a/b"))
        XCTAssertFalse(DestinationValidator.isDescendant("/a/b", of: "/a/b"))
        XCTAssertFalse(DestinationValidator.isDescendant("/a/bc", of: "/a/b"))
        XCTAssertFalse(DestinationValidator.isDescendant("/a", of: "/a/b"))
    }

    func testCanonicalPathResolvesSymlinks() throws {
        let real = try makeDirectory("Real")
        let shortcuts = try makeDirectory("Shortcuts")
        let link = shortcuts.appendingPathComponent("Link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        XCTAssertEqual(DestinationValidator.canonicalPath(link), DestinationValidator.canonicalPath(real))
    }
}
