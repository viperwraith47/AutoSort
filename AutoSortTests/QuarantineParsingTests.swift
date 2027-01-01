import XCTest
@testable import AutoSortCore

final class QuarantineParsingTests: XCTestCase {
    func testParsesDocumentedPayload() {
        let metadata = QuarantineParser.parse("0083;5f5b7c00;Safari;ABCD-1234")
        XCTAssertEqual(metadata?.flags, 0x83)
        XCTAssertEqual(metadata?.agentName, "Safari")
        XCTAssertEqual(metadata?.eventIdentifier, "ABCD-1234")
        XCTAssertNotNil(metadata?.timestamp)
        // 0x5f5b7c00 seconds after the Core Foundation epoch.
        XCTAssertEqual(
            metadata?.timestamp?.timeIntervalSinceReferenceDate ?? -1,
            TimeInterval(0x5f5b7c00),
            accuracy: 0.001
        )
    }

    func testEmptyAgentBecomesNil() {
        let metadata = QuarantineParser.parse("0083;5f5b7c00;;ABCD")
        XCTAssertNil(metadata?.agentName)
        XCTAssertEqual(metadata?.eventIdentifier, "ABCD")
    }

    func testMissingFieldsAreRejected() {
        XCTAssertNil(QuarantineParser.parse("0083"))
        XCTAssertNil(QuarantineParser.parse("0083;5f5b7c00"))
        XCTAssertNil(QuarantineParser.parse(""))
    }

    func testNonHexadecimalFlagsAreRejected() {
        XCTAssertNil(QuarantineParser.parse("zzzz;5f5b7c00;Safari;ABCD"))
    }

    func testExtraFieldsArePreservedOnlyAsFarAsNeeded() {
        let metadata = QuarantineParser.parse("0083;5f5b7c00;Mail;ID;extra")
        XCTAssertEqual(metadata?.agentName, "Mail")
        XCTAssertEqual(metadata?.eventIdentifier, "ID")
    }

    func testPayloadWithoutEventIdentifierIsAccepted() {
        let metadata = QuarantineParser.parse("0083;5f5b7c00;Firefox")
        XCTAssertEqual(metadata?.agentName, "Firefox")
        XCTAssertNil(metadata?.eventIdentifier)
    }

    func testProvisionalMappingRecognisesKnownAgentsCaseInsensitively() {
        let mapping = SourceMapping.provisional
        XCTAssertEqual(mapping.source(forAgentName: "Safari"), .application(.safari))
        XCTAssertEqual(mapping.source(forAgentName: "safari"), .application(.safari))
        XCTAssertEqual(mapping.source(forAgentName: "Google Chrome"), .application(.googleChrome))
        XCTAssertEqual(mapping.source(forAgentName: "Firefox"), .application(.firefox))
        XCTAssertEqual(mapping.source(forAgentName: "Mail"), .application(.mail))
        XCTAssertEqual(mapping.source(forAgentName: "Messages"), .application(.messages))
        XCTAssertEqual(mapping.source(forAgentName: "AirDrop"), .application(.airDrop))
    }

    func testUnrecognisedAndEmptyAgentsBecomeUnknown() {
        let mapping = SourceMapping.provisional
        XCTAssertEqual(mapping.source(forAgentName: "SomeRandomUpdater"), .unknown)
        XCTAssertEqual(mapping.source(forAgentName: ""), .unknown)
        XCTAssertEqual(mapping.source(forAgentName: "   "), .unknown)
    }

    func testEmptyMappingNeverGuesses() {
        XCTAssertEqual(SourceMapping.empty.source(forAgentName: "Safari"), .unknown)
    }
}
