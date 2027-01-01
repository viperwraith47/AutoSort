import Foundation

/// Everything the coordinator needs to ask the app about, without knowing about
/// SwiftUI, bookmarks, or the menu bar.
public protocol RoutingEnvironment: Sendable {
    func currentRules() async -> [Rule]
    func watchedFolderURL() async -> URL?
    /// Runs `body` with the destination's security scope held, so a move happens
    /// while the sandbox still considers the folder authorized.
    func withDestinationURL<T: Sendable>(
        for id: UUID,
        _ body: @Sendable (URL) throws -> T
    ) async throws -> T
    func isPaused() async -> Bool
}
