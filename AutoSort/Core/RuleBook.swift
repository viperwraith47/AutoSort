import Foundation

/// Anything written to disk carries a schema version so a future build can
/// refuse rather than guess.
public protocol VersionedDocument: Codable, Sendable {
    static var currentSchemaVersion: Int { get }
    var schemaVersion: Int { get }
}

/// The persisted rule set.
///
/// Folder references travel with their rules; there is no separate folder table
/// that could drift out of sync. Permissions are *not* here — they live in the
/// bookmark store keyed by `FolderReference.id`.
public struct RuleBook: VersionedDocument, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var rules: [Rule]
    /// The single folder AutoSort watches. Optional until the user picks one.
    public var watchedFolder: FolderReference?

    public init(
        schemaVersion: Int = RuleBook.currentSchemaVersion,
        rules: [Rule] = [],
        watchedFolder: FolderReference? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.rules = rules
        self.watchedFolder = watchedFolder
    }

    public var enabledRules: [Rule] { rules.filter(\.isEnabled) }

    /// Distinct folders referenced by any rule, in first-use order.
    public var destinations: [FolderReference] {
        var seen: Set<UUID> = []
        var result: [FolderReference] = []
        for rule in rules where !seen.contains(rule.destination.id) {
            seen.insert(rule.destination.id)
            result.append(rule.destination)
        }
        return result
    }

    public func destination(id: UUID) -> FolderReference? {
        destinations.first { $0.id == id }
    }

    /// Removes destination references no rule uses any more so their stored
    /// bookmarks can be dropped too.
    public var referencedDestinationIDs: Set<UUID> {
        Set(rules.map(\.destination.id))
    }
}

/// The portable, permission-free export format.
///
/// Contains predicates, enabled state, relative order, and a destination display
/// label — never bookmarks, tokens, absolute paths, or activity history.
public struct ExportedRuleBook: Codable, Equatable, Sendable {
    public static let formatIdentifier = "io.github.viperwraith47.AutoSort.rules"

    public var format: String
    public var schemaVersion: Int
    public var exportedAt: Date
    public var rules: [ExportedRule]

    public init(
        format: String = ExportedRuleBook.formatIdentifier,
        schemaVersion: Int = RuleBook.currentSchemaVersion,
        exportedAt: Date,
        rules: [ExportedRule]
    ) {
        self.format = format
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.rules = rules
    }
}

public struct ExportedRule: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var source: SourcePredicate
    public var fileType: FileTypePredicate
    public var filenameGlob: String?
    public var destinationLabel: String

    public init(
        isEnabled: Bool,
        source: SourcePredicate,
        fileType: FileTypePredicate,
        filenameGlob: String?,
        destinationLabel: String
    ) {
        self.isEnabled = isEnabled
        self.source = source
        self.fileType = fileType
        self.filenameGlob = filenameGlob
        self.destinationLabel = destinationLabel
    }
}

public enum RuleBookConversion {
    public static func export(_ book: RuleBook, at date: Date) -> ExportedRuleBook {
        ExportedRuleBook(
            exportedAt: date,
            rules: book.rules.map { rule in
                ExportedRule(
                    isEnabled: rule.isEnabled,
                    source: rule.source,
                    fileType: rule.fileType,
                    filenameGlob: rule.filenameGlob,
                    destinationLabel: rule.destination.displayLabel
                )
            }
        )
    }
}

public enum RuleImportError: Error, Equatable, Sendable {
    case unsupportedFormat(String)
    case unsupportedSchemaVersion(found: Int, supported: Int)
    case noRules
    case invalidRule(index: Int, message: String)
    case emptyDestinationLabel(index: Int)

    public var message: String {
        switch self {
        case .unsupportedFormat(let format):
            return "This file is not an AutoSort rules file (format “\(format)”)."
        case .unsupportedSchemaVersion(let found, let supported):
            return "This rules file uses version \(found); this build understands version \(supported)."
        case .noRules:
            return "This rules file contains no rules."
        case .invalidRule(let index, let detail):
            return "Rule \(index + 1) is invalid: \(detail)"
        case .emptyDestinationLabel(let index):
            return "Rule \(index + 1) has no destination label."
        }
    }
}

/// A validated rule waiting for its destination folder to be chosen.
public struct ImportedRuleCandidate: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let intendedEnabled: Bool
    public let source: SourcePredicate
    public let fileType: FileTypePredicate
    public let filenameGlob: String?
    public let destinationLabel: String

    public init(
        id: UUID = UUID(),
        intendedEnabled: Bool,
        source: SourcePredicate,
        fileType: FileTypePredicate,
        filenameGlob: String?,
        destinationLabel: String
    ) {
        self.id = id
        self.intendedEnabled = intendedEnabled
        self.source = source
        self.fileType = fileType
        self.filenameGlob = filenameGlob
        self.destinationLabel = destinationLabel
    }

    /// A provisional rule used for the pre-import preview. It is always disabled
    /// because its destination has not been authorized yet.
    public var previewRule: Rule {
        Rule(
            id: id,
            isEnabled: false,
            source: source,
            fileType: fileType,
            filenameGlob: filenameGlob,
            destination: FolderReference(id: id, displayLabel: destinationLabel)
        )
    }
}

public struct RuleImportPlan: Equatable, Sendable {
    public let candidates: [ImportedRuleCandidate]
    /// Destination labels in first-use order; the user must authorize each one.
    public let requiredDestinationLabels: [String]

    public init(candidates: [ImportedRuleCandidate], requiredDestinationLabels: [String]) {
        self.candidates = candidates
        self.requiredDestinationLabels = requiredDestinationLabels
    }
}

public enum RuleImportPlanner {
    /// Validates the *entire* document before anything is mutated. Any problem
    /// rejects the whole file, so an import can never half-apply.
    public static func plan(_ document: ExportedRuleBook) throws -> RuleImportPlan {
        guard document.format == ExportedRuleBook.formatIdentifier else {
            throw RuleImportError.unsupportedFormat(document.format)
        }
        guard document.schemaVersion == RuleBook.currentSchemaVersion else {
            throw RuleImportError.unsupportedSchemaVersion(
                found: document.schemaVersion,
                supported: RuleBook.currentSchemaVersion
            )
        }
        guard !document.rules.isEmpty else { throw RuleImportError.noRules }

        var candidates: [ImportedRuleCandidate] = []
        var labels: [String] = []
        var seenLabels: Set<String> = []

        for (index, exported) in document.rules.enumerated() {
            let label = exported.destinationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty else { throw RuleImportError.emptyDestinationLabel(index: index) }
            do {
                try exported.rule.validate()
            } catch let issue as Rule.ValidationIssue {
                throw RuleImportError.invalidRule(index: index, message: issue.message)
            }
            if !seenLabels.contains(label) {
                seenLabels.insert(label)
                labels.append(label)
            }
            candidates.append(
                ImportedRuleCandidate(
                    intendedEnabled: exported.isEnabled,
                    source: exported.source,
                    fileType: exported.fileType,
                    filenameGlob: exported.filenameGlob,
                    destinationLabel: label
                )
            )
        }

        return RuleImportPlan(candidates: candidates, requiredDestinationLabels: labels)
    }
}

extension ExportedRule {
    public var rule: Rule {
        Rule(
            isEnabled: isEnabled,
            source: source,
            fileType: fileType,
            filenameGlob: filenameGlob,
            destination: FolderReference(displayLabel: destinationLabel)
        )
    }
}
