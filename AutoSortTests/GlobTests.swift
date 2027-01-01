import XCTest
@testable import AutoSortCore

final class GlobTests: XCTestCase {
    func testStarMatchesAnySequence() throws {
        let glob = try Glob("invoice-*.pdf")
        XCTAssertTrue(glob.matches("invoice-2027.pdf"))
        XCTAssertTrue(glob.matches("invoice-.pdf"))
        XCTAssertFalse(glob.matches("invoice-2027.png"))
        XCTAssertFalse(glob.matches("my-invoice-2027.pdf"))
    }

    func testCompleteFilenameIncludingExtensionIsMatched() throws {
        let glob = try Glob("report")
        XCTAssertFalse(glob.matches("report.pdf"), "A bare pattern must not match a longer filename")
        XCTAssertTrue(glob.matches("report"))
    }

    func testQuestionMarkMatchesExactlyOneCharacter() throws {
        let glob = try Glob("file-?.txt")
        XCTAssertTrue(glob.matches("file-1.txt"))
        XCTAssertFalse(glob.matches("file-12.txt"))
        XCTAssertFalse(glob.matches("file-.txt"))
    }

    func testMatchingIsCaseInsensitive() throws {
        let glob = try Glob("Invoice-*.PDF")
        XCTAssertTrue(glob.matches("invoice-42.pdf"))
        XCTAssertTrue(glob.matches("INVOICE-42.PDF"))
    }

    func testOtherCharactersAreLiteral() throws {
        let glob = try Glob("a.b+c(d)[e]")
        XCTAssertTrue(glob.matches("A.B+C(D)[E]"))
        XCTAssertFalse(glob.matches("axb+c(d)[e]"), "A dot must not behave like a regex wildcard")
    }

    func testDoubleStarBehavesLikeStar() throws {
        let glob = try Glob("**.zip")
        XCTAssertTrue(glob.matches("archive.zip"))
        XCTAssertTrue(glob.matches("a.b.c.zip"))
    }

    func testUnicodeAndEmojiFilenames() throws {
        let glob = try Glob("café-*")
        XCTAssertTrue(glob.matches("CAFÉ-résumé.pdf"))
        XCTAssertTrue(glob.matches("café-🎉.txt"))
        let question = try Glob("📄?")
        XCTAssertTrue(question.matches("📄x"))
        XCTAssertFalse(question.matches("📄xy"))
    }

    func testStarAtBothEnds() throws {
        let glob = try Glob("*draft*")
        XCTAssertTrue(glob.matches("final-draft-v2.docx"))
        XCTAssertTrue(glob.matches("draft"))
        XCTAssertFalse(glob.matches("final.docx"))
    }

    func testInvalidPatternsAreRejected() {
        XCTAssertThrowsError(try Glob("")) { error in
            XCTAssertEqual(error as? Glob.InvalidReason, .emptyPattern)
        }
        XCTAssertThrowsError(try Glob("a/b")) { error in
            XCTAssertEqual(error as? Glob.InvalidReason, .containsPathSeparator)
        }
        XCTAssertThrowsError(try Glob("a\u{0}b")) { error in
            XCTAssertEqual(error as? Glob.InvalidReason, .containsNull)
        }
        XCTAssertThrowsError(try Glob(String(repeating: "a", count: Glob.maximumPatternLength + 1))) { error in
            XCTAssertEqual(error as? Glob.InvalidReason, .tooLong)
        }
    }

    func testValidatingInitializerReturnsNilForInvalidPatterns() {
        XCTAssertNil(Glob(validating: "a/b"))
        XCTAssertNotNil(Glob(validating: "*.pdf"))
        XCTAssertFalse(Glob.isValid(""))
        XCTAssertTrue(Glob.isValid("?txt"))
    }
}
