import Foundation

/// Identity of a mounted file system.
///
/// Taken from `statfs(2)`. Two paths are on the same volume when these match,
/// which is the only correct test: comparing path prefixes gets symlinks,
/// firmlinks (`/System/Volumes/Data`), and mount points wrong.
public struct VolumeIdentity: Hashable, Codable, Sendable {
    public var major: Int32
    public var minor: Int32

    public init(major: Int32, minor: Int32) {
        self.major = major
        self.minor = minor
    }
}

public struct VolumeInfo: Hashable, Sendable {
    public var identity: VolumeIdentity
    public var fileSystemType: String
    public var isLocal: Bool

    public init(identity: VolumeIdentity, fileSystemType: String, isLocal: Bool) {
        self.identity = identity
        self.fileSystemType = fileSystemType
        self.isLocal = isLocal
    }

    /// True for APFS/HFS and other locally attached disks.
    public var isLocalDisk: Bool { isLocal }
}

public enum VolumeResolverError: Error, Equatable, Sendable {
    case pathUnavailable(code: Int32, message: String)
}

public enum VolumeResolver {
    /// `MNT_LOCAL` from `sys/mount.h`. Swift does not import the full macro set,
    /// so the documented value is spelled out with its source.
    static let mountFlagLocal: UInt32 = 0x0000_1000

    /// File systems that are never eligible, even if a flag reports otherwise.
    private static let nonLocalFileSystems: Set<String> = [
        "nfs", "smbfs", "afpfs", "webdav", "cifs", "ftp", "cddafs", "osxfuse", "macfuse"
    ]

    public static func volume(at url: URL) throws -> VolumeInfo {
        var info = statfs()
        guard statfs(url.path, &info) == 0 else {
            let code = errno
            throw VolumeResolverError.pathUnavailable(
                code: code,
                message: String(cString: strerror(code))
            )
        }
        let typeName = withUnsafePointer(to: &info.f_fstypename) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
                String(cString: $0)
            }
        }
        let flaggedLocal = (info.f_flags & mountFlagLocal) != 0
        let isLocal = flaggedLocal && !nonLocalFileSystems.contains(typeName.lowercased())
        return VolumeInfo(
            identity: VolumeIdentity(major: info.f_fsid.val.0, minor: info.f_fsid.val.1),
            fileSystemType: typeName,
            isLocal: isLocal
        )
    }

    public static func isSameLocalVolume(_ first: URL, _ second: URL) throws -> Bool {
        let a = try volume(at: first)
        let b = try volume(at: second)
        return a.isLocal && b.isLocal && a.identity == b.identity
    }
}
