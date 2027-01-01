import Foundation

/// A stable identity for a file that survives renames but not replacement.
///
/// Device + inode is the cheapest local identity available and is what macOS
/// uses to distinguish "the same file, renamed" from "a different file that
/// happens to sit at the same path".
public struct FileIdentity: Hashable, Sendable, Codable {
    public var device: UInt64
    public var inode: UInt64

    public init(device: UInt64, inode: UInt64) {
        self.device = device
        self.inode = inode
    }
}

/// The filesystem shape of a directory entry, from `lstat(2)` plus resource values.
public enum EntryKind: String, Codable, Sendable, Hashable {
    case regularFile
    case directory
    case package
    case symbolicLink
    case other

    public var isFolderLike: Bool { self == .directory || self == .package }
}

/// An immutable description of a file at a moment in time.
public struct FileSnapshot: Hashable, Sendable {
    public var url: URL
    public var identity: FileIdentity
    public var fileName: String
    public var fileExtension: String?
    public var size: Int64
    public var modifiedAt: Date
    public var kind: EntryKind
    public var isHidden: Bool
    public var isTemporaryDownload: Bool
    public var source: SourceIdentity

    public init(
        url: URL,
        identity: FileIdentity,
        fileName: String,
        fileExtension: String?,
        size: Int64,
        modifiedAt: Date,
        kind: EntryKind,
        isHidden: Bool,
        isTemporaryDownload: Bool,
        source: SourceIdentity
    ) {
        self.url = url
        self.identity = identity
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.size = size
        self.modifiedAt = modifiedAt
        self.kind = kind
        self.isHidden = isHidden
        self.isTemporaryDownload = isTemporaryDownload
        self.source = source
    }

    /// Only newly-arrived, regular, visible, fully-named files are ever routed.
    public var isEligibleForRouting: Bool {
        kind == .regularFile && !isHidden && !isTemporaryDownload
    }
}

/// Names that macOS browsers and other download producers use while a file is
/// still being written.
///
/// This list is deliberately conservative: a false positive only delays routing,
/// while a false negative could move a half-written file.
public enum TemporaryDownload {
    public static let suffixes = [".part", ".download", ".crdownload", ".opdownload"]

    /// Chrome and Chromium create hidden `.com.google.Chrome.<random>` staging
    /// files and `*.crdownload` placeholders; Safari uses `.download`; Firefox
    /// uses `.part`.
    public static func isTemporaryDownloadName(_ name: String) -> Bool {
        let lowered = name.lowercased()
        if suffixes.contains(where: { lowered.hasSuffix($0) }) { return true }
        if lowered.hasPrefix(".com.google.chrome.") { return true }
        if lowered.hasPrefix("com.apple.safari.") && lowered.hasSuffix(".download") { return true }
        return false
    }

    /// The name without its temporary suffix, used to recognise a completion
    /// rename of a file that was already tracked during this session.
    public static func completionStem(for name: String) -> String? {
        let lowered = name.lowercased()
        for suffix in suffixes where lowered.hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return nil
    }
}
