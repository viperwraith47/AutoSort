import Foundation

/// Typed reasons a move can fail.
///
/// Every case leaves the source intact: AutoSort never deletes a file it could
/// not move, and never falls back to a copy-and-delete across volumes.
public enum MoveFailure: Error, Equatable, Hashable, Codable, Sendable {
    case sourceMissing
    case sourceChanged
    case sourceIsNotRegularFile
    case destinationUnavailable
    case destinationIsNotADirectory
    case destinationInsideWatchedFolder
    case destinationIsWatchedFolder
    case unsupportedVolume
    case permissionDenied
    case collisionRetriesExhausted
    case filesystem(code: Int32, message: String)

    public var title: String {
        switch self {
        case .sourceMissing: return "File disappeared"
        case .sourceChanged: return "File changed while sorting"
        case .sourceIsNotRegularFile: return "Not a regular file"
        case .destinationUnavailable: return "Destination unavailable"
        case .destinationIsNotADirectory: return "Destination is not a folder"
        case .destinationInsideWatchedFolder: return "Destination is inside Downloads"
        case .destinationIsWatchedFolder: return "Destination is Downloads"
        case .unsupportedVolume: return "Unsupported volume"
        case .permissionDenied: return "Permission denied"
        case .collisionRetriesExhausted: return "Too many name conflicts"
        case .filesystem: return "File system error"
        }
    }

    public var message: String {
        switch self {
        case .sourceMissing:
            return "The file was no longer in the watched folder, so nothing was moved."
        case .sourceChanged:
            return "The file was replaced or modified while AutoSort was checking it, so it was left in place."
        case .sourceIsNotRegularFile:
            return "Only regular files are moved. The entry was left alone."
        case .destinationUnavailable:
            return "The destination folder is missing or its permission was revoked."
        case .destinationIsNotADirectory:
            return "The destination is not a folder."
        case .destinationInsideWatchedFolder:
            return "The destination is inside the watched folder, which would cause files to be re-sorted forever."
        case .destinationIsWatchedFolder:
            return "The destination is the watched folder itself."
        case .unsupportedVolume:
            return "The destination is on a different or non-local volume. AutoSort only moves within one local disk."
        case .permissionDenied:
            return "The system denied access to the source or destination."
        case .collisionRetriesExhausted:
            return "AutoSort could not find a free filename after many attempts."
        case .filesystem(let code, let message):
            return "The file system returned an error (\(code)): \(message)"
        }
    }

    public var recoverySuggestion: String {
        switch self {
        case .destinationUnavailable, .destinationIsNotADirectory, .destinationInsideWatchedFolder,
             .destinationIsWatchedFolder, .unsupportedVolume, .permissionDenied:
            return "Choose a destination on the same disk, outside the watched folder, in Settings."
        case .sourceMissing, .sourceChanged:
            return "Nothing to do. AutoSort will try again the next time a file arrives."
        case .collisionRetriesExhausted:
            return "Move or rename the conflicting file in the destination, then try again."
        case .sourceIsNotRegularFile:
            return "Nothing to do."
        case .filesystem:
            return "Check that the disk has free space and is not reporting errors."
        }
    }

    /// Failures the user can fix, and which therefore deserve a repair action.
    public var isActionableByUser: Bool {
        switch self {
        case .destinationUnavailable, .destinationIsNotADirectory, .destinationInsideWatchedFolder,
             .destinationIsWatchedFolder, .unsupportedVolume, .permissionDenied:
            return true
        case .sourceMissing, .sourceChanged, .sourceIsNotRegularFile,
             .collisionRetriesExhausted, .filesystem:
            return false
        }
    }
}
