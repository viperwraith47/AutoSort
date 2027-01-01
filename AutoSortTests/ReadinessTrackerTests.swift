import XCTest
@testable import AutoSortCore

final class ReadinessTrackerTests: XCTestCase {
    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    func testReadyOnlyAfterThreeStableObservations() {
        var tracker = ReadinessTracker(requiredObservations: 3)
        XCTAssertFalse(tracker.observe(size: 10, modifiedAt: epoch))
        XCTAssertFalse(tracker.observe(size: 10, modifiedAt: epoch))
        XCTAssertTrue(tracker.observe(size: 10, modifiedAt: epoch))
        XCTAssertTrue(tracker.isReady)
    }

    func testSizeChangeResetsCount() {
        var tracker = ReadinessTracker(requiredObservations: 3)
        tracker.observe(size: 10, modifiedAt: epoch)
        tracker.observe(size: 10, modifiedAt: epoch)
        XCTAssertFalse(tracker.observe(size: 11, modifiedAt: epoch))
        XCTAssertEqual(tracker.consecutiveStableObservations, 1)
        XCTAssertFalse(tracker.observe(size: 11, modifiedAt: epoch))
        XCTAssertTrue(tracker.observe(size: 11, modifiedAt: epoch))
    }

    func testModificationDateChangeResetsCount() {
        var tracker = ReadinessTracker(requiredObservations: 3)
        tracker.observe(size: 10, modifiedAt: epoch)
        tracker.observe(size: 10, modifiedAt: epoch)
        XCTAssertFalse(tracker.observe(size: 10, modifiedAt: epoch.addingTimeInterval(1)))
        XCTAssertEqual(tracker.consecutiveStableObservations, 1)
    }

    func testResetClearsState() {
        var tracker = ReadinessTracker(requiredObservations: 2)
        tracker.observe(size: 5, modifiedAt: epoch)
        tracker.observe(size: 5, modifiedAt: epoch)
        XCTAssertTrue(tracker.isReady)
        tracker.reset()
        XCTAssertFalse(tracker.isReady)
        XCTAssertNil(tracker.lastSize)
        XCTAssertEqual(tracker.consecutiveStableObservations, 0)
    }

    func testSingleObservationRequirementIsReadyImmediately() {
        var tracker = ReadinessTracker(requiredObservations: 1)
        XCTAssertTrue(tracker.observe(size: 1, modifiedAt: epoch))
    }
}
