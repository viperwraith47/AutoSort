import Foundation

/// Somewhere to append routing attempts.
public protocol ActivityRecording: Sendable {
    func record(_ entry: ActivityEntry) async
}
