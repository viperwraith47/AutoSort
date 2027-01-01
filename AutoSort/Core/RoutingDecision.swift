import Foundation

/// Why a file was left where it was.
public enum LeaveInPlaceReason: Codable, Hashable, Sendable {
    case noRulesConfigured
    case noMatchingRule
    case sourceUnknownAndOnlySourceSpecificRules
    case notEligibleIneligibleEntry
    case monitoringPaused

    public var message: String {
        switch self {
        case .noRulesConfigured:
            return "No rules are configured, so the file stayed in the watched folder."
        case .noMatchingRule:
            return "No enabled rule matched the file."
        case .sourceUnknownAndOnlySourceSpecificRules:
            return "The file’s source is unknown and only source-specific rules applied."
        case .notEligibleIneligibleEntry:
            return "The entry was not an eligible new file."
        case .monitoringPaused:
            return "Monitoring was paused."
        }
    }
}

/// The outcome of evaluating one file against the rule list.
public enum RoutingDecision: Hashable, Sendable {
    case move(ruleID: UUID, ruleSummary: String, destination: FolderReference)
    case leaveInPlace(LeaveInPlaceReason)

    public var ruleID: UUID? {
        if case .move(let id, _, _) = self { return id }
        return nil
    }

    public var destination: FolderReference? {
        if case .move(_, _, let destination) = self { return destination }
        return nil
    }
}
