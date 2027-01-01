import Foundation

/// A single routing rule.
///
/// Predicates are combined with AND. An unset predicate is not "any value wins",
/// it simply constrains nothing; `specificity` counts how many of the three
/// predicates are actually specified so priority can be computed.
public struct Rule: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var isEnabled: Bool
    public var source: SourcePredicate
    public var fileType: FileTypePredicate
    public var filenameGlob: String?
    public var destination: FolderReference

    public init(
        id: UUID = UUID(),
        isEnabled: Bool = true,
        source: SourcePredicate = .anyApp,
        fileType: FileTypePredicate = .any,
        filenameGlob: String? = nil,
        destination: FolderReference
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.source = source
        self.fileType = fileType
        self.filenameGlob = filenameGlob
        self.destination = destination
    }

    /// How many of the three predicates are explicitly constrained.
    public var specificity: Int {
        var count = 0
        if source.isSpecific { count += 1 }
        if fileType.isSpecified { count += 1 }
        if let glob = filenameGlob, !glob.isEmpty { count += 1 }
        return count
    }

    public var compiledGlob: Glob? {
        guard let filenameGlob, !filenameGlob.isEmpty else { return nil }
        return Glob(validating: filenameGlob)
    }

    public enum ValidationIssue: Error, Equatable, Sendable {
        case invalidGlob(Glob.InvalidReason)
        case unreadableUniformTypeIdentifier(String)

        public var message: String {
            switch self {
            case .invalidGlob(let reason):
                switch reason {
                case .emptyPattern: return "Filename pattern is empty."
                case .containsPathSeparator: return "Filename patterns cannot contain “/”."
                case .containsNull: return "Filename patterns cannot contain a null character."
                case .tooLong: return "Filename pattern is too long."
                }
            case .unreadableUniformTypeIdentifier(let identifier):
                return "“\(identifier)” is not a type this Mac recognises."
            }
        }
    }

    /// Structural validation only. Destination authorization is checked by the
    /// folder-access service, not here.
    public func validate() throws {
        guard let filenameGlob, !filenameGlob.isEmpty else { return }
        do {
            _ = try Glob(filenameGlob)
        } catch let reason as Glob.InvalidReason {
            throw ValidationIssue.invalidGlob(reason)
        }
    }

    public var isValid: Bool { (try? validate()) != nil }

    /// True when the rule constrains nothing at all.
    public var isCatchAll: Bool {
        !source.isSpecific && !fileType.isSpecified && (filenameGlob?.isEmpty ?? true)
    }

    /// Evaluates the rule against a file. Disabled rules never match, and a rule
    /// holding a malformed glob never matches anything.
    public func matches(_ snapshot: FileSnapshot) -> Bool {
        guard isEnabled else { return false }
        guard source.matches(snapshot.source) else { return false }
        guard FileTypeMatcher.matches(
            fileType,
            filename: snapshot.fileName,
            fileExtension: snapshot.fileExtension
        ) else { return false }
        if let glob = filenameGlob, !glob.isEmpty {
            guard let compiled = Glob(validating: glob), compiled.matches(snapshot.fileName) else {
                return false
            }
        }
        return true
    }

    /// A one-line, human-readable description used in lists and activity rows.
    public var summary: String {
        var parts: [String] = []
        if source.isSpecific || fileType.isSpecified || !(filenameGlob?.isEmpty ?? true) {
            parts.append(source.displayName)
            if fileType.isSpecified { parts.append(fileType.displayName) }
            if let glob = filenameGlob, !glob.isEmpty { parts.append(glob) }
        } else {
            parts.append("Everything")
        }
        return parts.joined(separator: " · ")
    }

    /// The `source + type + name` triple, spelled out for the priority explanation.
    public var priorityDescription: String {
        var parts: [String] = [source.isSpecific ? "Source specific" : "Any App"]
        parts.append(fileType.isSpecified ? "typed" : "any type")
        parts.append((filenameGlob?.isEmpty == false) ? "named" : "any name")
        return parts.joined(separator: ", ")
    }
}
