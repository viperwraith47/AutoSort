import Foundation

/// The documented `com.apple.quarantine` payload:
/// `flags;hexTimestamp;agentName;eventIdentifier`.
public struct QuarantineMetadata: Hashable, Sendable {
    public var flags: Int
    public var timestamp: Date?
    public var agentName: String?
    public var eventIdentifier: String?

    public init(flags: Int, timestamp: Date?, agentName: String?, eventIdentifier: String?) {
        self.flags = flags
        self.timestamp = timestamp
        self.agentName = agentName
        self.eventIdentifier = eventIdentifier
    }
}

public enum QuarantineParser {
    public static let attributeName = "com.apple.quarantine"

    /// Parses the attribute payload. Returns `nil` for anything that does not
    /// have the documented shape — a malformed value is *unknown*, never guessed.
    public static func parse(_ raw: String) -> QuarantineMetadata? {
        let fields = raw.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        guard fields.count >= 3 else { return nil }
        guard let flags = Int(fields[0], radix: 16) ?? Int(fields[0]) else { return nil }

        let timestamp = UInt64(fields[1], radix: 16).map { value in
            // Quarantine timestamps are hexadecimal seconds since the Core
            // Foundation epoch (2001-01-01), not the Unix epoch.
            Date(timeIntervalSinceReferenceDate: TimeInterval(value))
        }

        let agent = fields[2].trimmingCharacters(in: .whitespacesAndNewlines)
        let identifier = fields.count > 3
            ? fields[3].trimmingCharacters(in: .whitespacesAndNewlines)
            : ""

        return QuarantineMetadata(
            flags: flags,
            timestamp: timestamp,
            agentName: agent.isEmpty ? nil : agent,
            eventIdentifier: identifier.isEmpty ? nil : identifier
        )
    }
}

/// Maps quarantine agent names to sources.
///
/// Every entry here is a *hypothesis* until the M0 real-download matrix confirms
/// it. The table is data, not code, so a failing M0 row is a one-line correction
/// rather than a logic change. Unmapped names always resolve to `.unknown`.
public struct SourceMapping: Sendable {
    private let agentNames: [String: SupportedSource]

    public init(agentNames: [String: SupportedSource]) {
        self.agentNames = Dictionary(
            uniqueKeysWithValues: agentNames.map { ($0.key.lowercased(), $0.value) }
        )
    }

    /// Provisional table. **Not yet validated against real samples.** See
    /// `docs/VERIFICATION.md`; the M0 six-source matrix is still open.
    public static let provisional = SourceMapping(agentNames: [
        "safari": .safari,
        "com.apple.safari": .safari,
        "google chrome": .googleChrome,
        "chrome": .googleChrome,
        "com.google.chrome": .googleChrome,
        "firefox": .firefox,
        "org.mozilla.firefox": .firefox,
        "mail": .mail,
        "com.apple.mail": .mail,
        "messages": .messages,
        "com.apple.mobilesms": .messages,
        "imessage": .messages,
        "airdrop": .airDrop,
        "com.apple.airdrop": .airDrop
    ])

    /// Only mappings the owner has confirmed from real samples.
    public static let empty = SourceMapping(agentNames: [:])

    public func source(forAgentName name: String) -> SourceIdentity {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty, let source = agentNames[key] else { return .unknown }
        return .application(source)
    }

    public var knownAgentNames: [String] { agentNames.keys.sorted() }
}

/// Reads source identity from quarantine metadata only.
///
/// Deliberately does not consult the foreground application, filenames, download
/// URLs, timing, or private quarantine databases.
public struct QuarantineOriginReader: Sendable {
    public let mapping: SourceMapping

    public init(mapping: SourceMapping = .provisional) {
        self.mapping = mapping
    }

    /// Returns `nil` when the file carries no quarantine attribute at all.
    public func metadata(at url: URL) throws -> QuarantineMetadata? {
        let raw = try readAttribute(at: url)
        guard let raw else { return nil }
        return QuarantineParser.parse(raw)
    }

    public func source(at url: URL) throws -> SourceIdentity {
        guard let metadata = try metadata(at: url), let agent = metadata.agentName else {
            return .unknown
        }
        return mapping.source(forAgentName: agent)
    }

    /// Reads the raw attribute string, or `nil` when absent.
    public func readAttribute(at url: URL) throws -> String? {
        let name = QuarantineParser.attributeName
        let size = getxattr(url.path, name, nil, 0, 0, 0)
        if size < 0 {
            if errno == ENOENT || errno == ENOATTR { return nil }
            return nil
        }
        guard size > 0 else { return nil }

        var buffer = [UInt8](repeating: 0, count: size)
        let read = getxattr(url.path, name, &buffer, size, 0, 0)
        guard read >= 0 else { return nil }
        return String(decoding: buffer.prefix(read), as: UTF8.self)
    }
}
