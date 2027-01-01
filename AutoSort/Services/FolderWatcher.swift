import Foundation
import CoreServices

/// A batch of file-system activity reported by the watcher.
///
/// The payload is intentionally coarse. FSEvents coalesces and sometimes drops
/// events, so the coordinator reconciles by listing the watched folder rather
/// than trusting any single event to describe reality.
public struct FolderChange: Sendable, Equatable {
    public var changedPaths: [String]
    public var requiresRescan: Bool
    public var rootUnavailable: Bool

    public init(changedPaths: [String] = [], requiresRescan: Bool = false, rootUnavailable: Bool = false) {
        self.changedPaths = changedPaths
        self.requiresRescan = requiresRescan
        self.rootUnavailable = rootUnavailable
    }
}

public enum FolderWatchError: Error, Equatable, Sendable {
    case rootMissing(path: String)
    case streamCreationFailed
    case streamStartFailed

    public var message: String {
        switch self {
        case .rootMissing:
            return "The watched folder no longer exists."
        case .streamCreationFailed:
            return "The file watcher could not be created."
        case .streamStartFailed:
            return "The file watcher could not start."
        }
    }
}

public protocol FolderWatching: AnyObject, Sendable {
    var isRunning: Bool { get }
    func start(root: URL, signalHandler: @escaping @Sendable (FolderChange) -> Void) throws
    func stop()
}

/// FSEvents-backed watcher for the direct children of one folder.
public final class FSEventFolderWatcher: FolderWatching, @unchecked Sendable {
    private let lock = NSLock()
    private let queue = DispatchQueue(
        label: "io.github.viperwraith47.AutoSort.fsevents",
        qos: .utility
    )
    private var stream: FSEventStreamRef?
    private var signalHandler: (@Sendable (FolderChange) -> Void)?
    private var rootPath: String?

    public init() {}

    deinit {
        stop()
    }

    public var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return stream != nil
    }

    public func start(root: URL, signalHandler: @escaping @Sendable (FolderChange) -> Void) throws {
        stop()

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: root.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw FolderWatchError.rootMissing(path: root.path)
        }

        lock.lock()
        self.signalHandler = signalHandler
        self.rootPath = root.path
        lock.unlock()

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let flags = UInt32(
            kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
                | kFSEventStreamCreateFlagWatchRoot
                | kFSEventStreamCreateFlagUseCFTypes
        )

        guard let created = FSEventStreamCreate(
            kCFAllocatorDefault,
            Self.callback,
            &context,
            [root.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.3,
            flags
        ) else {
            clearState()
            throw FolderWatchError.streamCreationFailed
        }

        FSEventStreamSetDispatchQueue(created, queue)
        guard FSEventStreamStart(created) else {
            FSEventStreamInvalidate(created)
            FSEventStreamRelease(created)
            clearState()
            throw FolderWatchError.streamStartFailed
        }

        lock.lock()
        stream = created
        lock.unlock()
    }

    public func stop() {
        lock.lock()
        let existing = stream
        stream = nil
        signalHandler = nil
        rootPath = nil
        lock.unlock()

        guard let existing else { return }
        FSEventStreamStop(existing)
        FSEventStreamInvalidate(existing)
        FSEventStreamRelease(existing)
    }

    private func clearState() {
        lock.lock()
        signalHandler = nil
        rootPath = nil
        lock.unlock()
    }

    /// Called on the watcher queue by the C callback.
    fileprivate func receive(
        eventCount: Int,
        eventPaths: UnsafeMutableRawPointer,
        eventFlags: UnsafePointer<FSEventStreamEventFlags>
    ) {
        let bridged = Unmanaged<CFArray>.fromOpaque(eventPaths).takeUnretainedValue() as NSArray
        let paths = bridged as? [String] ?? []

        lock.lock()
        let handler = signalHandler
        let root = rootPath
        lock.unlock()
        guard let handler else { return }

        var requiresRescan = false
        var rootUnavailable = false
        var changed: [String] = []

        for index in 0..<eventCount {
            let flags = eventFlags[index]
            let mustRescanFlags: [Int] = [
                kFSEventStreamEventFlagMustScanSubDirs,
                kFSEventStreamEventFlagUserDropped,
                kFSEventStreamEventFlagKernelDropped,
                kFSEventStreamEventFlagEventIdsWrapped
            ]
            for flag in mustRescanFlags where flags & FSEventStreamEventFlags(flag) != 0 {
                requiresRescan = true
            }
            if flags & FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged) != 0 {
                requiresRescan = true
                if let root, !FileManager.default.fileExists(atPath: root) {
                    rootUnavailable = true
                }
            }
            if index < paths.count { changed.append(paths[index]) }
        }

        handler(
            FolderChange(
                changedPaths: changed,
                requiresRescan: requiresRescan,
                rootUnavailable: rootUnavailable
            )
        )
    }

    private static let callback: FSEventStreamCallback = {
        _, contextInfo, eventCount, eventPaths, eventFlags, _ in
        guard let contextInfo else { return }
        let watcher = Unmanaged<FSEventFolderWatcher>
            .fromOpaque(contextInfo)
            .takeUnretainedValue()
        watcher.receive(
            eventCount: eventCount,
            eventPaths: eventPaths,
            eventFlags: eventFlags
        )
    }
}

/// A watcher a test drives directly. Mirrors the real one's contract without
/// touching the file system.
public final class SimulatedFolderWatcher: FolderWatching, @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable (FolderChange) -> Void)?
    private var running = false
    private var root: URL?

    public init() {}

    public var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return running
    }

    public var startedRoot: URL? {
        lock.lock()
        defer { lock.unlock() }
        return root
    }

    public func start(forTesting root: URL) {
        lock.lock()
        self.root = root
        running = true
        lock.unlock()
    }

    public func start(root: URL, signalHandler: @escaping @Sendable (FolderChange) -> Void) throws {
        lock.lock()
        handler = signalHandler
        running = true
        self.root = root
        lock.unlock()
    }

    public func stop() {
        lock.lock()
        handler = nil
        running = false
        lock.unlock()
    }

    public func emit(_ change: FolderChange = FolderChange(requiresRescan: true)) {
        lock.lock()
        let handler = self.handler
        lock.unlock()
        handler?(change)
    }
}
