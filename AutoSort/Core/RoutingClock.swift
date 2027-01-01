import Foundation

/// Time source for readiness sampling and activity timestamps.
///
/// Injected so tests never touch the wall clock or sleep for real.
public protocol RoutingClock: Sendable {
    var now: Date { get }
    /// Suspends for `seconds`. Must throw `CancellationError` when cancelled.
    func sleep(seconds: TimeInterval) async throws
}

public struct SystemRoutingClock: RoutingClock {
    public init() {}

    public var now: Date { Date() }

    public func sleep(seconds: TimeInterval) async throws {
        guard seconds > 0 else {
            try Task.checkCancellation()
            return
        }
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

/// A clock a test drives by hand.
///
/// Implemented with a lock rather than an actor: cancellation has to be
/// synchronised with registration without hopping tasks, otherwise a cancelled
/// candidate can leave an orphaned continuation behind and hang the test.
public final class ManualRoutingClock: RoutingClock, @unchecked Sendable {
    private let lock = NSLock()
    private var sleepers: [UUID: CheckedContinuation<Void, Error>] = [:]
    private var cancelledIdentifiers: Set<UUID> = []
    private var currentDate: Date

    public init(start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.currentDate = start
    }

    public var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return currentDate
    }

    public func sleep(seconds: TimeInterval) async throws {
        let identifier = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                var resumeImmediately = false
                lock.lock()
                if cancelledIdentifiers.remove(identifier) != nil {
                    resumeImmediately = true
                } else {
                    sleepers[identifier] = continuation
                }
                lock.unlock()
                if resumeImmediately {
                    continuation.resume(throwing: CancellationError())
                }
            }
        } onCancel: {
            self.cancelSleeper(identifier)
        }
    }

    private func cancelSleeper(_ identifier: UUID) {
        lock.lock()
        let continuation = sleepers.removeValue(forKey: identifier)
        if continuation == nil {
            // Cancellation raced ahead of registration; remember it so the
            // registration path resolves immediately instead of hanging.
            cancelledIdentifiers.insert(identifier)
        }
        lock.unlock()
        continuation?.resume(throwing: CancellationError())
    }

    public var pendingSleepCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return sleepers.count
    }

    /// Suspends until at least `count` sleeps are pending. Returns `false` if the
    /// deadline passes first, so a broken test fails loudly instead of hanging.
    @discardableResult
    public func waitForPendingSleeps(
        _ count: Int = 1,
        timeout: TimeInterval = 3
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            if pendingSleepCount >= count { return true }
            if Date() >= deadline { return false }
            await Task.yield()
            try? await Task.sleep(nanoseconds: 500_000)
        }
    }

    /// Releases every pending sleep and advances the clock.
    @discardableResult
    public func advance(by seconds: TimeInterval = 1) -> Int {
        lock.lock()
        currentDate = currentDate.addingTimeInterval(seconds)
        let pending = sleepers
        sleepers.removeAll()
        lock.unlock()
        for (_, continuation) in pending {
            continuation.resume()
        }
        return pending.count
    }

    public func setNow(_ date: Date) {
        lock.lock()
        currentDate = date
        lock.unlock()
    }
}
