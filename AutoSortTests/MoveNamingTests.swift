import XCTest
@testable import AutoSortCore

final class MoveNamingTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    func testAttemptZeroKeepsOriginalName() {
        XCTAssertEqual(MoveNaming.candidateName(originalName: "report.pdf", attempt: 0, date: date), "report.pdf")
    }

    func testFirstCollisionInsertsTimestampBeforeExtension() {
        let name = MoveNaming.candidateName(originalName: "report.pdf", attempt: 1, date: date)
        let stamp = MoveNaming.timestampSuffix(for: date)
        XCTAssertEqual(name, "report-\(stamp).pdf")
        XCTAssertEqual(stamp.count, 15)
        XCTAssertTrue(stamp.contains("-"))
    }

    func testLaterAttemptsAddNumericSuffix() {
        let name = MoveNaming.candidateName(originalName: "report.pdf", attempt: 3, date: date)
        XCTAssertEqual(name, "report-\(MoveNaming.timestampSuffix(for: date))-3.pdf")
    }

    func testFilesWithoutExtension() {
        let name = MoveNaming.candidateName(originalName: "README", attempt: 2, date: date)
        XCTAssertEqual(name, "README-\(MoveNaming.timestampSuffix(for: date))-2")
    }

    func testDotfilesKeepLeadingDotInStem() {
        let (stem, ext) = MoveNaming.split(".bashrc")
        XCTAssertEqual(stem, ".bashrc")
        XCTAssertNil(ext)
        let renamed = MoveNaming.candidateName(originalName: ".bashrc", attempt: 1, date: date)
        XCTAssertTrue(renamed.hasPrefix(".bashrc-"))
    }

    func testSplitSeparatesStemAndExtension() {
        let parts = MoveNaming.split("archive.tar.gz")
        XCTAssertEqual(parts.stem, "archive.tar")
        XCTAssertEqual(parts.extension, "gz")
    }

    func testFitTruncatesStemButPreservesExtension() {
        let long = String(repeating: "a", count: 300) + ".pdf"
        let fitted = MoveNaming.fit(long, originalName: long, maximumBytes: 255)
        XCTAssertLessThanOrEqual(fitted.utf8.count, 255)
        XCTAssertTrue(fitted.hasSuffix(".pdf"))
    }

    func testFitHandlesMultiByteCharactersWithoutSplittingThem() {
        let long = String(repeating: "é", count: 200) + ".txt"
        let fitted = MoveNaming.fit(long, originalName: long, maximumBytes: 40)
        XCTAssertLessThanOrEqual(fitted.utf8.count, 40)
        XCTAssertTrue(fitted.hasSuffix(".txt"))
        XCTAssertTrue(fitted.allSatisfy { $0.isLetter || $0 == "." || $0 == "t" || $0 == "x" })
    }

    func testGeneratedCollisionNameStaysWithinLimit() {
        let long = String(repeating: "b", count: 250) + ".jpeg"
        let candidate = MoveNaming.candidateName(originalName: long, attempt: 1, date: date)
        XCTAssertLessThanOrEqual(candidate.utf8.count, 255)
        XCTAssertTrue(candidate.hasSuffix(".jpeg"))
    }
}
