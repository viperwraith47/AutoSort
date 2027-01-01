import Foundation

/// Where AutoSort keeps its own documents.
///
/// Inside the sandbox this resolves to the app container's Application Support
/// directory, so nothing is written outside the container and nothing is written
/// into the user's own folders.
public enum AppStorageLocations {
    public static let directoryName = "AutoSort"

    public static func baseDirectory(fileManager: FileManager = .default) throws -> URL {
        let support = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = support.appendingPathComponent(directoryName, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static func rulesFile(in directory: URL) -> URL {
        directory.appendingPathComponent("rules.json", isDirectory: false)
    }

    public static func bookmarksFile(in directory: URL) -> URL {
        directory.appendingPathComponent("bookmarks.json", isDirectory: false)
    }

    public static func activityFile(in directory: URL) -> URL {
        directory.appendingPathComponent("activity.json", isDirectory: false)
    }
}
