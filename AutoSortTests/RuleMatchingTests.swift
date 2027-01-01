import XCTest
@testable import AutoSortCore

final class RuleMatchingTests: XCTestCase {
    private let matcher = RuleMatcher()

    // MARK: Predicate combinations

    func testAllPredicatesMustMatch() {
        let rule = Fixture.rule(
            source: .specific(.safari),
            fileType: .fileExtension("pdf"),
            glob: "invoice-*.pdf"
        )
        let matching = Fixture.snapshot("invoice-9.pdf", source: .application(.safari))
        XCTAssertTrue(rule.matches(matching))

        XCTAssertFalse(rule.matches(Fixture.snapshot("invoice-9.pdf", source: .application(.firefox))))
        XCTAssertFalse(rule.matches(Fixture.snapshot("invoice-9.png", source: .application(.safari))))
        XCTAssertFalse(rule.matches(Fixture.snapshot("receipt-9.pdf", source: .application(.safari))))
        XCTAssertFalse(rule.matches(Fixture.snapshot("invoice-9.pdf", source: .unknown)))
    }

    func testUnspecifiedPredicatesDoNotConstrain() {
        let onlyType = Fixture.rule(fileType: .fileExtension("pdf"))
        XCTAssertTrue(onlyType.matches(Fixture.snapshot("anything.pdf", source: .unknown)))
        XCTAssertTrue(onlyType.matches(Fixture.snapshot("ANYTHING.PDF", source: .application(.mail))))
        XCTAssertFalse(onlyType.matches(Fixture.snapshot("anything.txt")))

        let onlyName = Fixture.rule(glob: "*.zip")
        XCTAssertTrue(onlyName.matches(Fixture.snapshot("a.zip", source: .unknown, kind: .regularFile)))
        XCTAssertFalse(onlyName.matches(Fixture.snapshot("a.dmg")))
    }

    func testCatchAllRuleMatchesAnyFile() {
        let rule = Fixture.rule()
        XCTAssertTrue(rule.isCatchAll)
        XCTAssertTrue(rule.matches(Fixture.snapshot("anything.bin", source: .unknown)))
        XCTAssertTrue(rule.matches(Fixture.snapshot("photo.jpeg", source: .application(.mail))))
    }

    // MARK: Priority

    func testSourceSpecificRuleOutranksGenericRule() {
        let generic = Fixture.rule(source: .anyApp, fileType: .fileExtension("pdf"), glob: "invoice-*.pdf", destination: Fixture.destination("Generic"))
        let specific = Fixture.rule(source: .specific(.safari), destination: Fixture.destination("Safari"))

        let decision = matcher.decide(
            for: Fixture.snapshot("invoice-1.pdf", source: .application(.safari)),
            rules: [generic, specific]
        )
        XCTAssertEqual(decision.destination?.displayLabel, "Safari")
        XCTAssertEqual(decision.ruleID, specific.id)
    }

    func testSourceSpecificOutranksMoreSpecificGenericRuleEvenWhenListedLater() {
        let generic = Fixture.rule(source: .anyApp, fileType: .fileExtension("pdf"), glob: "*.pdf")
        let specific = Fixture.rule(source: .specific(.mail))
        let match = matcher.bestMatch(for: Fixture.snapshot("a.pdf", source: .application(.mail)), rules: [generic, specific])
        XCTAssertEqual(match?.rule.id, specific.id)
    }

    func testMoreSpecifiedPredicatesOutrankFewer() {
        let onePredicate = Fixture.rule(fileType: .fileExtension("pdf"), destination: Fixture.destination("Type only"))
        let twoPredicates = Fixture.rule(fileType: .fileExtension("pdf"), glob: "report-*.pdf", destination: Fixture.destination("Type and name"))

        let decision = matcher.decide(
            for: Fixture.snapshot("report-1.pdf"),
            rules: [onePredicate, twoPredicates]
        )
        XCTAssertEqual(decision.destination?.displayLabel, "Type and name")
    }

    func testThreePredicatesOutrankTwo() {
        let two = Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf"))
        let three = Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf"), glob: "*.pdf")
        let match = matcher.bestMatch(
            for: Fixture.snapshot("a.pdf", source: .application(.safari)),
            rules: [two, three]
        )
        XCTAssertEqual(match?.rule.id, three.id)
    }

    func testEarlierListPositionBreaksTies() {
        let first = Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf"), destination: Fixture.destination("First"))
        let second = Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf"), destination: Fixture.destination("Second"))
        let decision = matcher.decide(
            for: Fixture.snapshot("a.pdf", source: .application(.safari)),
            rules: [first, second]
        )
        XCTAssertEqual(decision.destination?.displayLabel, "First")
    }

    func testReorderingNeverLetsGenericRuleOverrideSourceSpecificRule() {
        let generic = Fixture.rule(source: .anyApp, fileType: .fileExtension("pdf"), glob: "*.pdf")
        let specific = Fixture.rule(source: .specific(.safari))
        let swapped = matcher.priorityOrdered([generic, specific])
        XCTAssertEqual(swapped.first?.rule.id, specific.id)
    }

    func testPriorityOrderedIsDeterministic() {
        let rules = [
            Fixture.rule(source: .anyApp),
            Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf")),
            Fixture.rule(source: .specific(.safari)),
            Fixture.rule(source: .anyApp, glob: "*.txt")
        ]
        let firstRun = matcher.priorityOrdered(rules).map(\.index)
        let secondRun = matcher.priorityOrdered(rules).map(\.index)
        XCTAssertEqual(firstRun, secondRun)
        XCTAssertEqual(firstRun, [1, 2, 3, 0])
    }

    // MARK: Disabled, empty, unknown

    func testDisabledRuleNeverMatches() {
        let disabled = Fixture.rule(enabled: false, source: .specific(.safari), fileType: .fileExtension("pdf"))
        XCTAssertFalse(disabled.matches(Fixture.snapshot("a.pdf", source: .application(.safari))))
        XCTAssertEqual(
            matcher.decide(for: Fixture.snapshot("a.pdf", source: .application(.safari)), rules: [disabled]),
            .leaveInPlace(.noMatchingRule)
        )
    }

    func testDisabledRuleIsSkippedInFavourOfAnEnabledOne() {
        let disabled = Fixture.rule(enabled: false, source: .specific(.safari))
        let enabled = Fixture.rule(source: .anyApp, destination: Fixture.destination("Fallback"))
        let decision = matcher.decide(for: Fixture.snapshot("a.pdf", source: .application(.safari)), rules: [disabled, enabled])
        XCTAssertEqual(decision.destination?.displayLabel, "Fallback")
    }

    func testEmptyRuleListLeavesFileInPlaceWithNoRulesReason() {
        XCTAssertEqual(
            matcher.decide(for: Fixture.snapshot("a.pdf"), rules: []),
            .leaveInPlace(.noRulesConfigured)
        )
    }

    func testNoMatchLeavesFileInPlace() {
        let rule = Fixture.rule(fileType: .fileExtension("pdf"))
        XCTAssertEqual(
            matcher.decide(for: Fixture.snapshot("a.txt"), rules: [rule]),
            .leaveInPlace(.noMatchingRule)
        )
    }

    func testUnknownSourceNeverMatchesSourceSpecificRule() {
        let rule = Fixture.rule(source: .specific(.safari), destination: Fixture.destination("Safari"))
        let decision = matcher.decide(for: Fixture.snapshot("a.pdf", source: .unknown), rules: [rule])
        XCTAssertEqual(decision, .leaveInPlace(.sourceUnknownAndOnlySourceSpecificRules))
    }

    func testUnknownSourceStillMatchesGenericRule() {
        let specific = Fixture.rule(source: .specific(.safari), destination: Fixture.destination("Safari"))
        let generic = Fixture.rule(fileType: .fileExtension("pdf"), destination: Fixture.destination("All PDFs"))
        let decision = matcher.decide(for: Fixture.snapshot("a.pdf", source: .unknown), rules: [specific, generic])
        XCTAssertEqual(decision.destination?.displayLabel, "All PDFs")
    }

    func testMalformedStoredGlobNeverMatches() {
        let rule = Fixture.rule(glob: "bad/pattern")
        XCTAssertFalse(rule.isValid)
        XCTAssertFalse(rule.matches(Fixture.snapshot("anything.pdf")))
        XCTAssertEqual(
            matcher.decide(for: Fixture.snapshot("anything.pdf"), rules: [rule]),
            .leaveInPlace(.noMatchingRule)
        )
    }

    func testRuleValidationRejectsPathSeparatorAndAcceptsEmptyGlob() throws {
        XCTAssertThrowsError(try Fixture.rule(glob: "a/b").validate())
        XCTAssertNoThrow(try Fixture.rule(glob: "*.pdf").validate())
        XCTAssertNoThrow(try Fixture.rule(glob: nil).validate())
    }

    func testSpecificityCountsOnlySpecifiedPredicates() {
        XCTAssertEqual(Fixture.rule().specificity, 0)
        XCTAssertEqual(Fixture.rule(source: .specific(.mail)).specificity, 1)
        XCTAssertEqual(Fixture.rule(fileType: .any, glob: "").specificity, 0)
        XCTAssertEqual(Fixture.rule(source: .specific(.mail), fileType: .fileExtension("eml"), glob: "*.eml").specificity, 3)
    }

    func testSummaryIsHumanReadable() {
        let rule = Fixture.rule(source: .specific(.safari), fileType: .fileExtension("pdf"), glob: "invoice-*.pdf")
        XCTAssertEqual(rule.summary, "Safari · .pdf · invoice-*.pdf")
        XCTAssertEqual(Fixture.rule().summary, "Everything")
    }
}
