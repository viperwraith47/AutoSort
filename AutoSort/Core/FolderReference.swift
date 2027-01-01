import Foundation

/// A durable label for a folder the user authorized.
///
/// The reference deliberately stores only a display label. The permission itself
/// lives in a security-scoped bookmark keyed by `id`, is excluded from export,
/// and is never rendered or logged as an absolute path.
public struct FolderReference: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var displayLabel: String

    public init(id: UUID = UUID(), displayLabel: String) {
        self.id = id
        self.displayLabel = displayLabel
    }

    /// Builds a label from the last one or two path components so that
    /// `Documents/Reading` stays distinguishable from `Archive/Reading` without
    /// exposing a full private path.
    public init(id: UUID = UUID(), labeling url: URL) {
        let components = url.standardizedFileURL.pathComponents
            .filter { $0 != "/" && !$0.isEmpty }
        let suffix = components.suffix(2).joined(separator: "/")
        self.init(id: id, displayLabel: suffix.isEmpty ? url.lastPathComponent : suffix)
    }
}
