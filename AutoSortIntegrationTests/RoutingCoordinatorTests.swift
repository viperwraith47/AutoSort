import XCTest
@testable import AutoSortCore

final class RoutingCoordinatorTests: IntegrationTestCase {
    private struct Harness {
        let coordinator: RoutingCoordinator
        let clock: ManualRoutingClock
        let environment: TestRoutingEnvironment
        let activity: InMemoryActivityRecorder
        let watched: URL
        let destination: URL
        let destinationReference: FolderReference
    }

    private func makeHarness(
        configure: ((FolderReference) -> [Rule])? = nil
    ) async throws -> Harness {
        let watched = try makeDirectory("Downloads")
        let destination = try makeDirectory("Documents/Reading")
        let reference = FolderReference(displayLabel: "Documents/Reading")
        let rules = configure?(reference) ?? [Rule(source: .anyApp, destination: reference)]
        let environment = TestRoutingEnvironment(
            rules: rules,
            watchedFolder: watched,
            destinations: [reference.id: destination]
        )
        let activity = InMemoryActivityRecorder()
        let clock = ManualRoutingClock()
        let coordinator = RoutingCoordinator(
            environment: environment,
            activity: activity,
            clock: clock,
            configuration: .init(
                readinessSampleCount: 3,
                readinessInterval: 1,
                maximumSamplesPerCandidate: 12
            )
        )
        _ = try await coordinator.establishBaseline(at: watched)
        await coordinator.setMonitoring()
        return Harness(
            coordinator: coordinator,
            clock: clock,
            environment: environment,
            activity: activity,
            watched: watched, destination: destination,
            destinationReference: reference
        )
    }

    /// Runs the two one-second readiness intervals a stable file needs.
    private func settle(_ harness: Harness) async {
        for _ in 0..<2 {
            let registered = await harness.clock.waitForPendingSleeps(1)
            XCTAssertTrue(registered, "A candidate should have scheduled its next readiness check")
            harness.clock.advance(by: 1)
        }
    }

    private func fileExists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    // MARK: Baseline

    func testBaselineLeavesPreExistingFilesUntouched() async throws {
        let harness = try await makeHarness()
        let existing = harness.watched.appendingPathComponent("already-here.pdf")
        try writeFile(existing)
        _ = try await harness.coordinator.establishBaseline(at: harness.watched)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        try await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertTrue(fileExists(existing))
        XCTAssertTrue(harness.activity.entries.isEmpty)
        let pending = await harness.coordinator.pendingCandidateCount()
        XCTAssertEqual(pending, 0)
    }

    func testModifyingABaselineFileNeverMakesItEligible() async throws {
        let harness = try await makeHarness()
        let existing = harness.watched.appendingPathComponent("old.pdf")
        try writeFile(existing, contents: "v1")
        _ = try await harness.coordinator.establishBaseline(at: harness.watched)

        try writeFile(existing, contents: "v2 - modified later")
        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        try await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertTrue(fileExists(existing))
        XCTAssertTrue(harness.activity.entries.isEmpty)
    }

    // MARK: Readiness

    func testNewFileMovesOnlyAfterThreeStableObservations() async throws {
        let harness = try await makeHarness()
        let incoming = harness.watched.appendingPathComponent("new.pdf")
        try writeFile(incoming)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        let firstSleep = await harness.clock.waitForPendingSleeps(1)
        XCTAssertTrue(firstSleep)
        harness.clock.advance(by: 1)

        let secondSleep = await harness.clock.waitForPendingSleeps(1)
        XCTAssertTrue(secondSleep)
        XCTAssertTrue(fileExists(incoming), "Two observations is not enough to move a file")

        harness.clock.advance(by: 1)
        let moved = await waitUntil { self.fileExists(harness.destination.appendingPathComponent("new.pdf")) }
        XCTAssertTrue(moved, "The file should move once it has been stable three times")
        XCTAssertFalse(fileExists(incoming))

        let recorded = await waitUntil { harness.activity.entries.count == 1 }
        XCTAssertTrue(recorded)
        XCTAssertEqual(harness.activity.entries.first?.outcome, .moved(finalFileName: "new.pdf"))
        XCTAssertEqual(harness.activity.entries.first?.destinationLabel, "Documents/Reading")
    }

    func testContinuedWritingResetsReadiness() async throws {
        let harness = try await makeHarness()
        let incoming = harness.watched.appendingPathComponent("growing.zip")
        try writeFile(incoming, contents: "12345")

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        _ = await harness.clock.waitForPendingSleeps(1)
        harness.clock.advance(by: 1)
        _ = await harness.clock.waitForPendingSleeps(1)

        try writeFile(incoming, contents: "1234567890")
        harness.clock.advance(by: 1)
        _ = await harness.clock.waitForPendingSleeps(1)
        XCTAssertTrue(fileExists(incoming), "A file that grew must restart its stability count")

        harness.clock.advance(by: 1)
        _ = await harness.clock.waitForPendingSleeps(1)
        XCTAssertTrue(fileExists(incoming), "Still only two stable observations after the reset")

        harness.clock.advance(by: 1)
        let moved = await waitUntil { self.fileExists(harness.destination.appendingPathComponent("growing.zip")) }
        XCTAssertTrue(moved)
    }

    // MARK: Deduplication and bursts

    func testCoalescedSignalsProduceExactlyOneMove() async throws {
        let harness = try await makeHarness()
        let incoming = harness.watched.appendingPathComponent("once.pdf")
        try writeFile(incoming)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        await harness.coordinator.handle(FolderChange(changedPaths: [incoming.path], requiresRescan: true))

        let pending = await harness.coordinator.pendingCandidateCount()
        XCTAssertEqual(pending, 1, "Repeated signals for one file must not queue duplicate work")

        await settle(harness)
        let moved = await waitUntil { self.fileExists(harness.destination.appendingPathComponent("once.pdf")) }
        XCTAssertTrue(moved)

        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(harness.activity.entries.count, 1)
    }

    func testBurstOfTwentyFilesProducesTwentyUniqueMoves() async throws {
        let harness = try await makeHarness()
        var names: [String] = []
        for index in 0..<20 {
            let name = String(format: "burst-%02d.txt", index)
            names.append(name)
            try writeFile(harness.watched.appendingPathComponent(name))
        }

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        let firstRound = await harness.clock.waitForPendingSleeps(20, timeout: 10)
        XCTAssertTrue(firstRound, "All 20 candidates should be waiting on readiness")
        harness.clock.advance(by: 1)

        let secondRound = await harness.clock.waitForPendingSleeps(20, timeout: 10)
        XCTAssertTrue(secondRound)
        harness.clock.advance(by: 1)

        let allMoved = await waitUntil(timeout: 20) {
            names.allSatisfy { self.fileExists(harness.destination.appendingPathComponent($0)) }
        }
        XCTAssertTrue(allMoved)

        let allRecorded = await waitUntil { harness.activity.entries.count == 20 }
        XCTAssertTrue(allRecorded)
        XCTAssertEqual(Set(harness.activity.entries.map(\.fileName)).count, 20)
        let leftoverFiles = try FileManager.default.contentsOfDirectory(atPath: harness.watched.path)
        XCTAssertTrue(leftoverFiles.isEmpty, "No file should be left behind or duplicated")
    }

    // MARK: Temporary downloads

    func testTemporaryDownloadIsNotMovedUntilItsCompletionRename() async throws {
        let harness = try await makeHarness()
        let temporary = harness.watched.appendingPathComponent("archive.zip.crdownload")
        try writeFile(temporary, contents: "partial bytes")

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        try await Task.sleep(nanoseconds: 200_000_000)
        var pending = await harness.coordinator.pendingCandidateCount()
        XCTAssertEqual(pending, 0, "Temporary downloads must not be queued for routing")
        XCTAssertTrue(fileExists(temporary))

        let finalName = harness.watched.appendingPathComponent("archive.zip")
        try FileManager.default.moveItem(at: temporary, to: finalName)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        pending = await harness.coordinator.pendingCandidateCount()
        XCTAssertEqual(pending, 1, "The completion rename should make the file eligible")

        await settle(harness)
        let moved = await waitUntil { self.fileExists(harness.destination.appendingPathComponent("archive.zip")) }
        XCTAssertTrue(moved)
        XCTAssertEqual(harness.activity.entries.first?.fileName, "archive.zip")
    }

    func testBaselineTemporaryDownloadDoesNotBecomeEligible() async throws {
        let harness = try await makeHarness()
        let temporary = harness.watched.appendingPathComponent("old.zip.crdownload")
        try writeFile(temporary)
        _ = try await harness.coordinator.establishBaseline(at: harness.watched)

        let finalName = harness.watched.appendingPathComponent("old.zip")
        try FileManager.default.moveItem(at: temporary, to: finalName)
        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertTrue(fileExists(finalName), "A partial download that predates monitoring is not new work")
        XCTAssertTrue(harness.activity.entries.isEmpty)
    }

    // MARK: Pause and resume

    func testPausePreventsMovesAndResumeDoesNotBackfill() async throws {
        let harness = try await makeHarness()
        let incoming = harness.watched.appendingPathComponent("paused.pdf")
        try writeFile(incoming)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        _ = await harness.clock.waitForPendingSleeps(1)

        await harness.coordinator.pause()
        harness.clock.advance(by: 1)
        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertTrue(fileExists(incoming), "Pausing must cancel pending readiness work")
        XCTAssertTrue(harness.activity.entries.isEmpty)

        await harness.coordinator.resume()
        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        harness.clock.advance(by: 1)
        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertTrue(fileExists(incoming), "Files that arrived while paused must not be backfilled")
        XCTAssertTrue(harness.activity.entries.isEmpty)
    }

    func testEnvironmentPauseIsHonouredAtRoutingTime() async throws {
        let harness = try await makeHarness()
        let incoming = harness.watched.appendingPathComponent("race.pdf")
        try writeFile(incoming)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        _ = await harness.clock.waitForPendingSleeps(1)
        harness.environment.update(paused: true)
        harness.clock.advance(by: 1)
        _ = await harness.clock.waitForPendingSleeps(1)
        harness.clock.advance(by: 1)
        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertTrue(fileExists(incoming), "A paused app must not move the file")
    }

    // MARK: Outcomes

    func testUnmatchedFileStaysInPlaceAndIsRecorded() async throws {
        let harness = try await makeHarness { reference in
            [Rule(fileType: .fileExtension("pdf"), destination: reference)]
        }
        let incoming = harness.watched.appendingPathComponent("notes.txt")
        try writeFile(incoming)

        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        await settle(harness)

        let recorded = await waitUntil { harness.activity.entries.count == 1 }
        XCTAssertTrue(recorded)
        XCTAssertEqual(harness.activity.entries.first?.outcome, .leftInPlace(reason: .noMatchingRule))
        XCTAssertTrue(fileExists(incoming))
    }

    func testUnauthorizedDestinationIsReportedAsFailure() async throws {
        let harness = try await makeHarness()
        harness.environment.update(destinations: [:])

        let incoming = harness.watched.appendingPathComponent("orphan.pdf")
        try writeFile(incoming)
        await harness.coordinator.handle(FolderChange(requiresRescan: true))
        await settle(harness)

        let recorded = await waitUntil { harness.activity.entries.count == 1 }
        XCTAssertTrue(recorded)
        XCTAssertEqual(harness.activity.entries.first?.outcome, .failed(.destinationUnavailable))
        XCTAssertTrue(fileExists(incoming), "A failed move must leave the file where it was")
    }
}
