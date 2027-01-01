import Foundation

/// Decides when a file has stopped growing.
///
/// A file is ready once its size *and* modification time have been observed
/// unchanged `requiredObservations` times, `interval` apart. This is a heuristic,
/// not proof that the producer closed the file: an application that pauses for
/// longer than the sampling window before writing again can still be moved
/// mid-flight. That limitation is documented in the README.
public struct ReadinessTracker: Sendable, Equatable {
    public let requiredObservations: Int
    private(set) public var consecutiveStableObservations: Int
    private(set) public var lastSize: Int64?
    private(set) public var lastModified: Date?

    public init(requiredObservations: Int = 3) {
        self.requiredObservations = max(1, requiredObservations)
        self.consecutiveStableObservations = 0
    }

    /// Records one observation. Returns `true` when the file is considered ready.
    @discardableResult
    public mutating func observe(size: Int64, modifiedAt: Date) -> Bool {
        if lastSize == size, lastModified == modifiedAt {
            consecutiveStableObservations += 1
        } else {
            consecutiveStableObservations = 1
            lastSize = size
            lastModified = modifiedAt
        }
        return isReady
    }

    public var isReady: Bool {
        consecutiveStableObservations >= requiredObservations
    }

    public mutating func reset() {
        consecutiveStableObservations = 0
        lastSize = nil
        lastModified = nil
    }
}
