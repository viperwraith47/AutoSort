import Foundation
import UniformTypeIdentifiers

/// The file-type half of a rule predicate.
///
/// Stored as data (never as a live `UTType`) so documents stay portable and
/// decodable on any machine; conformance is resolved at match time.
public enum FileTypePredicate: Codable, Hashable, Sendable {
    case any
    case fileExtension(String)
    case uniformType(identifier: String)

    public var isSpecified: Bool {
        if case .any = self { return false }
        return true
    }

    /// Normalizes a user-supplied extension: trims whitespace, drops any leading
    /// dots, lowercases. Returns `nil` for anything that cannot be an extension.
    public static func normalizedExtension(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while value.hasPrefix(".") { value.removeFirst() }
        guard !value.isEmpty else { return nil }
        guard !value.contains("/"), !value.contains("\u{0}") else { return nil }
        return value
    }

    /// Builds an extension predicate, normalizing as it goes.
    public static func extensionPredicate(_ raw: String) -> FileTypePredicate? {
        guard let normalized = normalizedExtension(raw) else { return nil }
        return .fileExtension(normalized)
    }

    /// Builds a UTType predicate from an extension, e.g. `.png` -> `public.png`.
    public static func typePredicate(forExtension raw: String) -> FileTypePredicate? {
        guard let normalized = normalizedExtension(raw),
              let type = UTType(filenameExtension: normalized) else { return nil }
        return .uniformType(identifier: type.identifier)
    }

    public var displayName: String {
        switch self {
        case .any:
            return "Any type"
        case .fileExtension(let ext):
            return ".\(ext)"
        case .uniformType(let identifier):
            if let type = UTType(identifier), let description = type.localizedDescription {
                return description
            }
            return identifier
        }
    }

    /// The extension compared against, if this predicate is extension-based.
    public var extensionValue: String? {
        if case .fileExtension(let ext) = self { return ext }
        return nil
    }
}

/// Resolves `FileTypePredicate` values against real filenames.
public enum FileTypeMatcher {
    /// Normalizes an extension taken from a filename. Returns `nil` when the
    /// filename has no extension.
    public static func fileExtension(of filename: String) -> String? {
        // `NSString.pathExtension` treats a leading dot as "no extension", which
        // is the behavior we want for `.DS_Store`-style dotfiles.
        let ext = (filename as NSString).pathExtension
        guard !ext.isEmpty else { return nil }
        return FileTypePredicate.normalizedExtension(ext)
    }

    public static func matches(
        _ predicate: FileTypePredicate,
        filename: String,
        fileExtension: String?
    ) -> Bool {
        switch predicate {
        case .any:
            return true
        case .fileExtension(let wanted):
            guard let actual = fileExtension ?? Self.fileExtension(of: filename) else { return false }
            return actual == wanted.lowercased()
        case .uniformType(let identifier):
            guard let wantedType = UTType(identifier) else { return false }
            guard let ext = fileExtension ?? Self.fileExtension(of: filename) else {
                // Files without an extension can still declare a UTType; the only
                // extension-free case we can resolve is an exact identifier match.
                return false
            }
            guard let actualType = UTType(filenameExtension: ext) else { return false }
            return actualType.conforms(to: wantedType)
        }
    }
}
