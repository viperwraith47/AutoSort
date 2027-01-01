import XCTest
@testable import AutoSortCore

final class SourceIdentityTests: XCTestCase {
    func testUnknownIsDisplayedAsUnknown() {
        XCTAssertEqual(SourceIdentity.unknown.displayName, "Unknown")
        XCTAssertTrue(SourceIdentity.unknown.isUnknown)
        XCTAssertNil(SourceIdentity.unknown.supportedSource)
    }

    func testCanonicalIdentifiersAreStableRawValues() {
        XCTAssertEqual(SupportedSource.safari.canonicalIdentifier, "safari")
        XCTAssertEqual(SupportedSource.googleChrome.canonicalIdentifier, "googleChrome")
        XCTAssertEqual(SupportedSource.airDrop.canonicalIdentifier, "airDrop")
        XCTAssertEqual(SupportedSource.allCases.count, 6)
    }

    func testAnyAppMatchesEverythingIncludingUnknown() {
        XCTAssertTrue(SourcePredicate.anyApp.matches(.unknown))
        XCTAssertTrue(SourcePredicate.anyApp.matches(.application(.safari)))
    }

    func testSpecificSourceMatchesOnlyItselfAndNeverUnknown() {
        let predicate = SourcePredicate.specific(.safari)
        XCTAssertTrue(predicate.matches(.application(.safari)))
        XCTAssertFalse(predicate.matches(.application(.firefox)))
        XCTAssertFalse(predicate.matches(.unknown))
    }
}
