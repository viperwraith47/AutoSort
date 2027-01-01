import XCTest
@testable import AutoSortCore

final class ImportExportTests: XCTestCase {
    private func sampleBook() -> RuleBook {
        let destination = FolderReference(displayLabel: "Documents/Bills")
        return RuleBook(
            rules: [
                Rule(
                    isEnabled: true,
                    source: .specific(.safari),
                    fileType: .fileExtension("pdf"),
                    filenameGlob: "invoice-*.pdf",
                    destination: destination
                ),
                Rule(
                    isEnabled: false,
                    source: .anyApp,
                    fileType: .uniformType(identifier: "public.image"),
                    destination: FolderReference(displayLabel: "Pictures/Received")
                )
            ],
            watchedFolder: FolderReference(displayLabel: "Downloads")
        )
    }

    func testExportContainsNoPermissionsOrAbsolutePaths() throws {
        let exported = RuleBookConversion.export(sampleBook(), at: Date(timeIntervalSince1970: 1_700_000_000))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let json = try String(decoding: encoder.encode(exported), as: UTF8.self)

        XCTAssertFalse(json.lowercased().contains("bookmark"))
        XCTAssertFalse(json.contains("/Users/"))
        XCTAssertFalse(json.contains("/Volumes/"))
        XCTAssertTrue(json.contains("Documents/Bills"))
        XCTAssertTrue(json.contains("public.image"))
    }

    func testExportPreservesOrderEnabledStateAndPredicates() throws {
        let book = sampleBook()
        let exported = RuleBookConversion.export(book, at: Date(timeIntervalSince1970: 1_700_000_000))

        XCTAssertEqual(exported.rules.count, 2)
        XCTAssertEqual(exported.rules[0].isEnabled, true)
        XCTAssertEqual(exported.rules[1].isEnabled, false)
        XCTAssertEqual(exported.rules[0].source, .specific(.safari))
        XCTAssertEqual(exported.rules[0].fileType, .fileExtension("pdf"))
        XCTAssertEqual(exported.rules[0].filenameGlob, "invoice-*.pdf")
        XCTAssertEqual(exported.rules[0].destinationLabel, "Documents/Bills")
    }

    func testRoundTripThroughEncodedData() throws {
        let exported = RuleBookConversion.export(sampleBook(), at: Date(timeIntervalSince1970: 1_700_000_000))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(exported)
        let decoded = try decoder.decode(ExportedRuleBook.self, from: data)
        XCTAssertEqual(decoded, exported)

        let plan = try RuleImportPlanner.plan(decoded)
        XCTAssertEqual(plan.candidates.count, 2)
        XCTAssertEqual(plan.requiredDestinationLabels, ["Documents/Bills", "Pictures/Received"])
        XCTAssertEqual(plan.candidates[0].source, .specific(.safari))
        XCTAssertEqual(plan.candidates[0].intendedEnabled, true)
        XCTAssertEqual(plan.candidates[1].intendedEnabled, false)
    }

    func testImportAssignsFreshIdentifiers() throws {
        let exported = RuleBookConversion.export(sampleBook(), at: Date())
        let plan = try RuleImportPlanner.plan(exported)
        let ids = Set(plan.candidates.map(\.id))
        XCTAssertEqual(ids.count, 2, "Each imported rule needs its own identifier")
        XCTAssertFalse(ids.contains(where: { sampleBook().rules.map(\.id).contains($0) }))
    }

    func testRequiredDestinationsAreDeduplicatedInOrder() throws {
        let destination = ExportedRule(
            isEnabled: true,
            source: .anyApp,
            fileType: .fileExtension("pdf"),
            filenameGlob: nil,
            destinationLabel: "Shared"
        )
        let document = ExportedRuleBook(exportedAt: Date(), rules: [destination, destination])
        let plan = try RuleImportPlanner.plan(document)
        XCTAssertEqual(plan.requiredDestinationLabels, ["Shared"])
        XCTAssertEqual(plan.candidates.count, 2)
    }

    func testImportRejectsWrongFormat() {
        let document = ExportedRuleBook(format: "something-else", exportedAt: Date(), rules: [
            ExportedRule(isEnabled: true, source: .anyApp, fileType: .any, filenameGlob: nil, destinationLabel: "A")
        ])
        XCTAssertThrowsError(try RuleImportPlanner.plan(document)) { error in
            XCTAssertEqual(error as? RuleImportError, .unsupportedFormat("something-else"))
        }
    }

    func testImportRejectsUnsupportedSchemaVersion() {
        let document = ExportedRuleBook(schemaVersion: 7, exportedAt: Date(), rules: [
            ExportedRule(isEnabled: true, source: .anyApp, fileType: .any, filenameGlob: nil, destinationLabel: "A")
        ])
        XCTAssertThrowsError(try RuleImportPlanner.plan(document)) { error in
            XCTAssertEqual(error as? RuleImportError, .unsupportedSchemaVersion(found: 7, supported: 1))
        }
    }

    func testImportRejectsEmptyRuleList() {
        let document = ExportedRuleBook(exportedAt: Date(), rules: [])
        XCTAssertThrowsError(try RuleImportPlanner.plan(document)) { error in
            XCTAssertEqual(error as? RuleImportError, .noRules)
        }
    }

    func testImportRejectsInvalidGlobWithoutPartialAcceptance() {
        let good = ExportedRule(isEnabled: true, source: .anyApp, fileType: .fileExtension("pdf"), filenameGlob: "*.pdf", destinationLabel: "A")
        let bad = ExportedRule(isEnabled: true, source: .anyApp, fileType: .any, filenameGlob: "bad/pattern", destinationLabel: "B")
        let document = ExportedRuleBook(exportedAt: Date(), rules: [good, bad])
        XCTAssertThrowsError(try RuleImportPlanner.plan(document)) { error in
            guard case .invalidRule(let index, _) = error as? RuleImportError else {
                return XCTFail("Expected invalidRule, got \(error)")
            }
            XCTAssertEqual(index, 1)
        }
    }

    func testImportRejectsEmptyDestinationLabel() {
        let document = ExportedRuleBook(exportedAt: Date(), rules: [
            ExportedRule(isEnabled: true, source: .anyApp, fileType: .any, filenameGlob: nil, destinationLabel: "   ")
        ])
        XCTAssertThrowsError(try RuleImportPlanner.plan(document)) { error in
            XCTAssertEqual(error as? RuleImportError, .emptyDestinationLabel(index: 0))
        }
    }

    func testSyntheticExampleFileIsAcceptedByThePlanner() throws {
        let exampleURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("docs/examples/AutoSort-Rules.example.json")
        let data = try Data(contentsOf: exampleURL)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let document = try decoder.decode(ExportedRuleBook.self, from: data)
        let plan = try RuleImportPlanner.plan(document)

        XCTAssertEqual(plan.candidates.count, 3)
        XCTAssertEqual(
            plan.requiredDestinationLabels,
            ["Documents/Bills", "Pictures/Received", "Downloads/Archives"]
        )
        XCTAssertEqual(plan.candidates.map(\.intendedEnabled), [true, true, false])
        XCTAssertEqual(plan.candidates[0].source, .specific(.safari))
        XCTAssertEqual(plan.candidates[1].fileType, .uniformType(identifier: "public.image"))
    }
}
