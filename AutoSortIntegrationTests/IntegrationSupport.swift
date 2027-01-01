import Foundation
import XCTest
@testable import AutoSortCore

/// Rules, watched folder, and destination lookups the coordinator can ask about.
final class TestRoutingEnvironment: RoutingEnvironment, @unchecked Sendable {
    private let lock = NSLock()
    private var rules: [Rule]
    private var watchedFolder: URL?
    private var destinations: [UUID: URL]
    private var paused: Bool

    init(
        rules: [Rule] = [],
        watchedFolder: URL? = nil,
        destinations: [UUID: URL] = [:],
        paused: Bool = false
    ) {
        self.rules = rules
        self.watchedFolder = watchedFolder
        self.destinations = destinations
        self.paused = paused
    }

    func update(rules: [Rule]) { locked { self.rules = rules } }
    func update(watchedFolder: URL?) { locked { self.watchedFolder = watchedFolder } }
    func update(destinations: [UUID: URL]) { locked { self.destinations = destinations } }
    func update(paused: Bool) { locked { self.paused = paused } }

    func currentRules() async -> [Rule] { locked { rules } }

    func watchedFolderURL() async -> URL? { locked { watchedFolder } }

    func withDestinationURL<T: Sendable>(
        for id: UUID,
        _ body: @Sendable (URL) throws -> T
    ) async throws -> T {
        let url: URL? = locked { destinations[id] }
        guard let url else { throw FolderAccessError.bookmarkUnavailable }
        return try body(url)
    }

    func isPaused() async -> Bool { locked { paused } }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}

final class InMemoryActivityRecorder: ActivityRecording, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [ActivityEntry] = []

    func record(_ entry: ActivityEntry) async {
        locked { stored.append(entry) }
    }

    var entries: [ActivityEntry] {
        locked { stored }
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}

/// Base class providing a disposable directory per test. Nothing here ever
/// touches the user's real Downloads folder.
class IntegrationTestCase: XCTestCase {
    private(set) var root: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("AutoSortIntegration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    @discardableResult
    func makeDirectory(_ relativePath: String) throws -> URL {
        let url = root.appendingPathComponent(relativePath, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func writeFile(_ url: URL, contents: String = "hello") throws {
        try contents.data(using: .utf8)!.write(to: url, options: [])
    }

    func waitUntil(
        timeout: TimeInterval = 10,
        _ condition: @escaping () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return condition()
    }
}

/// A thread-safe one-shot flag for watcher callbacks.
final class SignalFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var fired = false

    func fire() {
        lock.lock()
        fired = true
        lock.unlock()
    }

    var hasFired: Bool {
        lock.lock()
        defer { lock.unlock() }
        return fired
    }
}

enum QuarantineAttribute {
    static let name = "com.apple.quarantine"

    @discardableResult
    static func set(_ value: String, on url: URL) -> Bool {
        let bytes = Array(value.utf8)
        return bytes.withUnsafeBufferPointer { buffer in
            setxattr(url.path, name, buffer.baseAddress, bytes.count, 0, 0) == 0
        }
    }

    static func read(from url: URL) -> String? {
        let size = getxattr(url.path, name, nil, 0, 0, 0)
        guard size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        let read = getxattr(url.path, name, &buffer, size, 0, 0)
        guard read > 0 else { return nil }
        return String(decoding: buffer.prefix(read), as: UTF8.self)
    }
}
