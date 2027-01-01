import Foundation

/// The result recorded for one routing attempt.
public enum ActivityOutcome: Hashable, Codable, Sendable {
    case moved(finalFileName: String)
    case leftInPlace(reason: LeaveInPlaceReason)
    case failed(MoveFailure)

    public var isSuccess: Bool {
        if case .moved = self { return true }
        return false
    }

    public var shortLabel: String {
        switch self {
        case .moved: return "Moved"
        case .leftInPlace: return "Left in place"
        case .failed: return "Failed"
        }
    }

    public var detail: String {
        switch self {
        case .moved(let finalFileName):
            return "Moved as “\(finalFileName)”."
        case .leftInPlace(let reason):
            return reason.message
        case .failed(let failure):
            return failure.message
        }
    }
}

/// One row of the activity log.
///
/// Deliberately stores no absolute paths: only the filename, the destination
/// label, and the destination reference so "Reveal in Finder" can be resolved
/// live, and only while permission still exists.
public struct ActivityEntry: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var fileName: String
    public var source: SourceIdentity
    public var ruleID: UUID?
    public var ruleSummary: String?
    public var destinationID: UUID?
    public var destinationLabel: String?
    public var finalFileName: String?
    public var outcome: ActivityOutcome

    public init(
        id: UUID = UUID(),
        timestamp: Date,
        fileName: String,
        source: SourceIdentity,
        ruleID: UUID? = nil,
        ruleSummary: String? = nil,
        destinationID: UUID? = nil,
        destinationLabel: String? = nil,
        finalFileName: String? = nil,
        outcome: ActivityOutcome
    ) {
        self.id = id
        self.timestamp = timestamp
        self.fileName = fileName
        self.source = source
        self.ruleID = ruleID
        self.ruleSummary = ruleSummary
        self.destinationID = destinationID
        self.destinationLabel = destinationLabel
        self.finalFileName = finalFileName
        self.outcome = outcome
    }

    /// The name that would exist in the destination, when the move succeeded.
    public var resolvableFileName: String? {
        guard case .moved(let finalName) = outcome else { return nil }
        return finalFileName ?? finalName
    }
}
