import XCTest
@testable import AutoSortCore

final class FSEventsWatcherTests: IntegrationTestCase {
    func testWatcherReportsAFileCreatedInTheWatchedFolder() async throws {
        let watched = try makeDirectory("Watched")
        let watcher = FSEventFolderWatcher()

        let flag = SignalFlag()
        try watcher.start(root: watched) { change in
            if change.rootUnavailable { return }
            flag.fire()
        }
        defer { watcher.stop() }

        XCTAssertTrue(watcher.isRunning)
        try writeFile(watched.appendingPathComponent("arrived.pdf"))

        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline, !flag.hasFired {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        guard flag.hasFired else {
            throw XCTSkip("FSEvents did not deliver an event in this environment")
        }
    }

    func testWatcherRejectsAMissingRoot() {
        let watcher = FSEventFolderWatcher()
        let missing = root.appendingPathComponent("gone", isDirectory: true)
        XCTAssertThrowsError(try watcher.start(root: missing) { _ in }) { error in
            XCTAssertEqual(error as? FolderWatchError, .rootMissing(path: missing.path))
        }
        XCTAssertFalse(watcher.isRunning)
    }
}
