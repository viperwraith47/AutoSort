import Foundation

/// Enforces what a destination folder must be before any move is attempted.
public struct DestinationValidator: Sendable {
    public init() {}

    public func validate(destination: URL, watchedFolder: URL) throws {
        let inspector = FileInspector()

        // Resolve symlinks before inspecting. A user may legitimately pick a
        // folder that is reached through a link, but a link that lands inside
        // the watched folder must be recognised as such rather than treated as
        // an unrelated directory.
        let resolvedWatched = watchedFolder.resolvingSymlinksInPath().standardizedFileURL
        let resolvedDestination = destination.resolvingSymlinksInPath().standardizedFileURL

        let watchedInfo: stat
        do {
            watchedInfo = try inspector.lstatInfo(at: resolvedWatched)
        } catch {
            throw MoveFailure.destinationUnavailable
        }
        guard watchedInfo.st_mode & UInt16(S_IFMT) == UInt16(S_IFDIR) else {
            throw MoveFailure.destinationUnavailable
        }

        let destinationInfo: stat
        do {
            destinationInfo = try inspector.lstatInfo(at: resolvedDestination)
        } catch {
            throw MoveFailure.destinationUnavailable
        }
        guard destinationInfo.st_mode & UInt16(S_IFMT) == UInt16(S_IFDIR) else {
            throw MoveFailure.destinationIsNotADirectory
        }

        let canonicalDestination = resolvedDestination.path
        let canonicalWatched = resolvedWatched.path
        if canonicalDestination == canonicalWatched {
            throw MoveFailure.destinationIsWatchedFolder
        }
        if Self.isDescendant(canonicalDestination, of: canonicalWatched) {
            throw MoveFailure.destinationInsideWatchedFolder
        }

        let destinationVolume: VolumeInfo
        do {
            destinationVolume = try VolumeResolver.volume(at: resolvedDestination)
        } catch {
            throw MoveFailure.destinationUnavailable
        }
        guard destinationVolume.isLocal else { throw MoveFailure.unsupportedVolume }

        let watchedVolume: VolumeInfo
        do {
            watchedVolume = try VolumeResolver.volume(at: resolvedWatched)
        } catch {
            throw MoveFailure.destinationUnavailable
        }
        guard destinationVolume.identity == watchedVolume.identity else {
            throw MoveFailure.unsupportedVolume
        }

        guard FileManager.default.isWritableFile(atPath: resolvedDestination.path) else {
            throw MoveFailure.permissionDenied
        }
    }

    /// True when `path` exists strictly below `ancestor`.
    public static func isDescendant(_ path: String, of ancestor: String) -> Bool {
        let parentComponents = URL(fileURLWithPath: ancestor).pathComponents
        let childComponents = URL(fileURLWithPath: path).pathComponents
        guard childComponents.count > parentComponents.count else { return false }
        return Array(childComponents.prefix(parentComponents.count)) == parentComponents
    }

    /// Resolves symlinks and standardizes components so containment checks cannot
    /// be defeated by a link that points into the watched folder.
    public static func canonicalPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().standardizedFileURL.path
    }
}
