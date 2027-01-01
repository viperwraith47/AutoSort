import Foundation

public struct MoveResult: Sendable, Equatable {
    public let finalURL: URL
    public let originalName: String
    public let finalName: String

    public init(finalURL: URL, originalName: String, finalName: String) {
        self.finalURL = finalURL
        self.originalName = originalName
        self.finalName = finalName
    }

    public var wasRenamed: Bool { finalName != originalName }
}

public protocol FileMoving: Sendable {
    func move(
        snapshot: FileSnapshot,
        into destinationDirectory: URL,
        watchedFolder: URL,
        now: Date
    ) throws -> MoveResult
}

/// Moves files with `renamex_np(..., RENAME_EXCL)`.
///
/// That single call is the collision-safety mechanism: the kernel fails with
/// `EEXIST` rather than overwriting, so there is no check-then-act window for
/// another process to race into. There is no copy-and-delete fallback, so a
/// cross-volume destination is an error rather than a slow, lossy path.
public struct ExclusiveFileMover: FileMoving, Sendable {
    public static let maximumNameAttempts = 50

    private let inspector: FileInspector
    private let validator: DestinationValidator

    public init(inspector: FileInspector = FileInspector(), validator: DestinationValidator = DestinationValidator()) {
        self.inspector = inspector
        self.validator = validator
    }

    public func move(
        snapshot: FileSnapshot,
        into destinationDirectory: URL,
        watchedFolder: URL,
        now: Date
    ) throws -> MoveResult {
        let sourceURL = snapshot.url

        // Revalidate identity immediately before moving: a candidate may have
        // been replaced while it waited for readiness.
        let current: FileIdentity
        do {
            current = try inspector.identity(at: sourceURL)
        } catch {
            throw MoveFailure.sourceMissing
        }
        guard current == snapshot.identity else { throw MoveFailure.sourceChanged }

        guard let info = try? inspector.lstatInfo(at: sourceURL) else {
            throw MoveFailure.sourceMissing
        }
        guard info.st_mode & UInt16(S_IFMT) == UInt16(S_IFREG) else {
            throw MoveFailure.sourceIsNotRegularFile
        }

        try validator.validate(destination: destinationDirectory, watchedFolder: watchedFolder)

        var lastCollision: MoveFailure?
        for attempt in 0..<Self.maximumNameAttempts {
            let name = MoveNaming.candidateName(
                originalName: snapshot.fileName,
                attempt: attempt,
                date: now
            )
            let target = destinationDirectory.appendingPathComponent(name, isDirectory: false)

            if renamex_np(sourceURL.path, target.path, UInt32(RENAME_EXCL)) == 0 {
                return MoveResult(
                    finalURL: target,
                    originalName: snapshot.fileName,
                    finalName: name
                )
            }

            let code = errno
            switch code {
            case EEXIST, ENOTEMPTY:
                lastCollision = .collisionRetriesExhausted
                continue
            case EXDEV:
                throw MoveFailure.unsupportedVolume
            case EACCES, EPERM:
                throw MoveFailure.permissionDenied
            case ENOENT:
                // Either the source or the destination directory disappeared.
                throw inspector.exists(at: sourceURL)
                    ? MoveFailure.destinationUnavailable
                    : MoveFailure.sourceMissing
            case ENAMETOOLONG:
                throw MoveFailure.filesystem(code: code, message: "Name is too long for the destination.")
            default:
                throw MoveFailure.filesystem(
                    code: code,
                    message: String(cString: strerror(code))
                )
            }
        }
        throw lastCollision ?? .collisionRetriesExhausted
    }
}
