import Foundation

public enum FileInspectionError: Error, Equatable, Sendable {
    case missing(path: String)
    case unavailable(path: String, code: Int32, message: String)

    public var message: String {
        switch self {
        case .missing:
            return "The entry is no longer in the watched folder."
        case .unavailable(_, let code, let detail):
            return "The entry could not be inspected (\(code)): \(detail)"
        }
    }
}

/// Reads the filesystem facts AutoSort needs, without following symbolic links.
public struct FileInspector: Sendable {
    public init() {}

    public func identity(at url: URL) throws -> FileIdentity {
        let info = try lstatInfo(at: url)
        return FileIdentity(
            device: UInt64(bitPattern: Int64(info.st_dev)),
            inode: info.st_ino
        )
    }

    public func exists(at url: URL) -> Bool {
        (try? lstatInfo(at: url)) != nil
    }

    public func snapshot(at url: URL, source: SourceIdentity) throws -> FileSnapshot {
        let info = try lstatInfo(at: url)
        let kind = Self.entryKind(for: url, mode: info.st_mode)
        let name = url.lastPathComponent
        let values = try? url.resourceValues(forKeys: [.isHiddenKey, .fileSizeKey, .contentModificationDateKey])

        let isHidden = name.hasPrefix(".") || (values?.isHidden ?? false)
        let size = Int64(info.st_size)
        // A symlink's own modification time is what `lstat` reports; that is the
        // value that changes when the link itself is retargeted, which is what we
        // care about for identity revalidation.
        let modifiedAt = Date(
            timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec)
                + TimeInterval(info.st_mtimespec.tv_nsec) / 1_000_000_000
        )

        return FileSnapshot(
            url: url,
            identity: FileIdentity(
                device: UInt64(bitPattern: Int64(info.st_dev)),
                inode: info.st_ino
            ),
            fileName: name,
            fileExtension: FileTypeMatcher.fileExtension(of: name),
            size: size,
            modifiedAt: modifiedAt,
            kind: kind,
            isHidden: isHidden,
            isTemporaryDownload: TemporaryDownload.isTemporaryDownloadName(name),
            source: source
        )
    }

    /// Direct children only. Watching is explicitly non-recursive, so recovery
    /// scans use the same rule.
    public func topLevelEntries(in root: URL) throws -> [URL] {
        do {
            return try FileManager.default.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey],
                options: []
            )
        } catch let error as NSError {
            if error.domain == NSCocoaErrorDomain, error.code == NSFileReadNoSuchFileError {
                throw FileInspectionError.missing(path: root.path)
            }
            throw FileInspectionError.unavailable(
                path: root.path,
                code: Int32(error.code),
                message: error.localizedDescription
            )
        }
    }

    public func lstatInfo(at url: URL) throws -> stat {
        var info = stat()
        guard lstat(url.path, &info) == 0 else {
            let code = errno
            if code == ENOENT || code == ENOTDIR {
                throw FileInspectionError.missing(path: url.path)
            }
            throw FileInspectionError.unavailable(
                path: url.path,
                code: code,
                message: String(cString: strerror(code))
            )
        }
        return info
    }

    static func entryKind(for url: URL, mode: UInt16) -> EntryKind {
        switch mode & UInt16(S_IFMT) {
        case UInt16(S_IFLNK):
            return .symbolicLink
        case UInt16(S_IFDIR):
            let isPackage = (try? url.resourceValues(forKeys: [.isPackageKey]))?.isPackage ?? false
            return isPackage ? .package : .directory
        case UInt16(S_IFREG):
            return .regularFile
        default:
            return .other
        }
    }
}
