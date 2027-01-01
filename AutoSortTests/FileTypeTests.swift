import XCTest
import UniformTypeIdentifiers
@testable import AutoSortCore

final class FileTypeTests: XCTestCase {
    func testExtensionNormalization() {
        XCTAssertEqual(FileTypePredicate.normalizedExtension("PDF"), "pdf")
        XCTAssertEqual(FileTypePredicate.normalizedExtension(".pdf"), "pdf")
        XCTAssertEqual(FileTypePredicate.normalizedExtension("  .PDF  "), "pdf")
        XCTAssertEqual(FileTypePredicate.normalizedExtension("..tar"), "tar")
        XCTAssertNil(FileTypePredicate.normalizedExtension(""))
        XCTAssertNil(FileTypePredicate.normalizedExtension("   "))
        XCTAssertNil(FileTypePredicate.normalizedExtension("a/b"))
        XCTAssertNil(FileTypePredicate.normalizedExtension("."))
    }

    func testExtensionPredicateBuildsNormalizedValue() {
        XCTAssertEqual(FileTypePredicate.extensionPredicate(".PDF"), .fileExtension("pdf"))
        XCTAssertNil(FileTypePredicate.extensionPredicate("   "))
    }

    func testUniformTypePredicateResolvesFromExtension() {
        XCTAssertEqual(FileTypePredicate.typePredicate(forExtension: "PNG"), .uniformType(identifier: "public.png"))
        XCTAssertNil(FileTypePredicate.typePredicate(forExtension: ""))
    }

    func testExtensionExtractionFromFilenames() {
        XCTAssertEqual(FileTypeMatcher.fileExtension(of: "Report.PDF"), "pdf")
        XCTAssertEqual(FileTypeMatcher.fileExtension(of: "archive.tar.gz"), "gz")
        XCTAssertNil(FileTypeMatcher.fileExtension(of: "README"))
        XCTAssertNil(FileTypeMatcher.fileExtension(of: ".gitignore"))
        XCTAssertNil(FileTypeMatcher.fileExtension(of: "trailing."))
    }

    func testExtensionPredicateMatchesCaseInsensitively() {
        let predicate = FileTypePredicate.fileExtension("pdf")
        XCTAssertTrue(FileTypeMatcher.matches(predicate, filename: "a.PDF", fileExtension: "pdf"))
        XCTAssertTrue(FileTypeMatcher.matches(predicate, filename: "a.PDF", fileExtension: nil))
        XCTAssertFalse(FileTypeMatcher.matches(predicate, filename: "a.txt", fileExtension: "txt"))
        XCTAssertFalse(FileTypeMatcher.matches(predicate, filename: "noextension", fileExtension: nil))
    }

    func testAnyPredicateMatchesEverything() {
        XCTAssertTrue(FileTypeMatcher.matches(.any, filename: "anything", fileExtension: nil))
        XCTAssertTrue(FileTypeMatcher.matches(.any, filename: "a.pdf", fileExtension: "pdf"))
    }

    func testUniformTypeConformanceUsesFamilies() {
        let image = FileTypePredicate.uniformType(identifier: UTType.image.identifier)
        XCTAssertTrue(FileTypeMatcher.matches(image, filename: "photo.png", fileExtension: "png"))
        XCTAssertTrue(FileTypeMatcher.matches(image, filename: "photo.jpeg", fileExtension: "jpeg"))
        XCTAssertFalse(FileTypeMatcher.matches(image, filename: "document.pdf", fileExtension: "pdf"))
    }

    func testPDFIsNotAnImage() {
        let image = FileTypePredicate.uniformType(identifier: UTType.image.identifier)
        XCTAssertFalse(FileTypeMatcher.matches(image, filename: "invoice.pdf", fileExtension: "pdf"))
    }

    func testUnknownUniformTypeIdentifierNeverMatches() {
        let bogus = FileTypePredicate.uniformType(identifier: "io.github.viperwraith47.not-a-real-type")
        XCTAssertFalse(FileTypeMatcher.matches(bogus, filename: "a.pdf", fileExtension: "pdf"))
    }

    func testSpecifiedFlag() {
        XCTAssertFalse(FileTypePredicate.any.isSpecified)
        XCTAssertTrue(FileTypePredicate.fileExtension("pdf").isSpecified)
        XCTAssertTrue(FileTypePredicate.uniformType(identifier: "public.pdf").isSpecified)
    }

    func testDisplayNames() {
        XCTAssertEqual(FileTypePredicate.any.displayName, "Any type")
        XCTAssertEqual(FileTypePredicate.fileExtension("pdf").displayName, ".pdf")
        XCTAssertFalse(FileTypePredicate.uniformType(identifier: "public.pdf").displayName.isEmpty)
    }
}
