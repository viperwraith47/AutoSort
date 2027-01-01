import Foundation

/// A whole-filename wildcard matcher.
///
/// Contract: matches the complete filename including its extension,
/// case-insensitively. `*` matches any sequence of characters, `?` matches
/// exactly one character, and every other character is literal. There is no
/// regex, no bracket syntax, no escaping, and no shell interpretation.
public struct Glob: Hashable, Sendable {
    public enum InvalidReason: String, Error, Equatable, Sendable {
        case emptyPattern
        case containsPathSeparator
        case containsNull
        case tooLong
    }

    /// Longest accepted pattern. Filenames cannot exceed 255 bytes on APFS and
    /// an unbounded pattern is never useful, so cap it rather than allocate.
    public static let maximumPatternLength = 1024

    public let pattern: String
    private let tokens: [Character]

    public init(_ pattern: String) throws {
        if pattern.isEmpty { throw InvalidReason.emptyPattern }
        if pattern.count > Self.maximumPatternLength { throw InvalidReason.tooLong }
        if pattern.contains("/") { throw InvalidReason.containsPathSeparator }
        if pattern.contains("\u{0}") { throw InvalidReason.containsNull }
        self.pattern = pattern
        self.tokens = Array(pattern.lowercased())
    }

    /// Non-throwing convenience for values that already came from validated storage.
    public init?(validating pattern: String) {
        try? self.init(pattern)
    }

    public static func isValid(_ pattern: String) -> Bool {
        (try? Glob(pattern)) != nil
    }

    public func matches(_ filename: String) -> Bool {
        let subject = Array(filename.lowercased())
        var subjectIndex = 0
        var patternIndex = 0
        var lastStarIndex = -1
        var subjectResumeIndex = 0

        while subjectIndex < subject.count {
            if patternIndex < tokens.count,
               tokens[patternIndex] == "?" || tokens[patternIndex] == subject[subjectIndex] {
                subjectIndex += 1
                patternIndex += 1
            } else if patternIndex < tokens.count, tokens[patternIndex] == "*" {
                lastStarIndex = patternIndex
                subjectResumeIndex = subjectIndex
                patternIndex += 1
            } else if lastStarIndex >= 0 {
                patternIndex = lastStarIndex + 1
                subjectResumeIndex += 1
                subjectIndex = subjectResumeIndex
            } else {
                return false
            }
        }

        while patternIndex < tokens.count, tokens[patternIndex] == "*" {
            patternIndex += 1
        }

        return patternIndex == tokens.count
    }

    /// Number of characters that a `*`-free pattern contributes literally. Used
    /// only to produce readable summaries; never used for matching.
    public var literalLength: Int {
        tokens.filter { $0 != "*" && $0 != "?" }.count
    }
}
