import Foundation

/// A source application whose download origin AutoSort can identify from
/// quarantine metadata.
///
/// Only sources that have been validated against real samples belong here. The
/// canonical `rawValue` is what gets persisted; localized labels are presentation
/// only and must never be written to disk.
public enum SupportedSource: String, Codable, CaseIterable, Sendable, Hashable {
    case safari
    case googleChrome
    case firefox
    case mail
    case messages
    case airDrop

    public var canonicalIdentifier: String { rawValue }

    public var displayName: String {
        switch self {
        case .safari: return "Safari"
        case .googleChrome: return "Google Chrome"
        case .firefox: return "Firefox"
        case .mail: return "Mail"
        case .messages: return "Messages"
        case .airDrop: return "AirDrop"
        }
    }

    /// The source as an untrusted observer would describe it: derived from
    /// quarantine metadata, never from filenames, timing, or the foreground app.
    public var identity: SourceIdentity { .application(self) }
}

/// What AutoSort believes produced a file.
///
/// `.unknown` is a first-class value: it means the metadata was absent,
/// malformed, truncated, or described an agent that has not been validated. A
/// rule that names a specific source never matches `.unknown`.
public enum SourceIdentity: Codable, Hashable, Sendable {
    case application(SupportedSource)
    case unknown

    public static let unknownDisplayName = "Unknown"

    public var supportedSource: SupportedSource? {
        if case .application(let source) = self { return source }
        return nil
    }

    public var isUnknown: Bool { supportedSource == nil }

    public var displayName: String {
        supportedSource?.displayName ?? Self.unknownDisplayName
    }
}

/// The source half of a rule predicate.
public enum SourcePredicate: Codable, Hashable, Sendable {
    case anyApp
    case specific(SupportedSource)

    public var isSpecific: Bool {
        if case .specific = self { return true }
        return false
    }

    public var displayName: String {
        switch self {
        case .anyApp: return "Any App"
        case .specific(let source): return source.displayName
        }
    }

    public func matches(_ identity: SourceIdentity) -> Bool {
        switch self {
        case .anyApp:
            return true
        case .specific(let wanted):
            return identity.supportedSource == wanted
        }
    }
}
