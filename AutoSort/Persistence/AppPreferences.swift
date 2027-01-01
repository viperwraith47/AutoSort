import Foundation

/// Simple UI state. Anything the user could lose sleep over lives in the JSON
/// documents instead; this holds only cheap, reconstructible flags.
public final class AppPreferences: @unchecked Sendable {
    private enum Key {
        static let isPaused = "isPaused"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let watchedFolderID = "watchedFolderReferenceID"
        static let lastLaunchedVersion = "lastLaunchedVersion"
    }

    private let defaults: UserDefaults
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// An isolated suite so tests never touch real preferences.
    public convenience init(isolatedSuiteName name: String) {
        guard let defaults = UserDefaults(suiteName: name) else {
            self.init(defaults: .standard)
            return
        }
        defaults.removePersistentDomain(forName: name)
        self.init(defaults: defaults)
    }

    public var isPaused: Bool {
        get {
            lock.lock(); defer { lock.unlock() }
            return defaults.bool(forKey: Key.isPaused)
        }
        set {
            lock.lock(); defer { lock.unlock() }
            defaults.set(newValue, forKey: Key.isPaused)
        }
    }

    public var hasCompletedOnboarding: Bool {
        get {
            lock.lock(); defer { lock.unlock() }
            return defaults.bool(forKey: Key.hasCompletedOnboarding)
        }
        set {
            lock.lock(); defer { lock.unlock() }
            defaults.set(newValue, forKey: Key.hasCompletedOnboarding)
        }
    }

    public var watchedFolderReferenceID: UUID? {
        get {
            lock.lock(); defer { lock.unlock() }
            guard let raw = defaults.string(forKey: Key.watchedFolderID) else { return nil }
            return UUID(uuidString: raw)
        }
        set {
            lock.lock(); defer { lock.unlock() }
            if let newValue {
                defaults.set(newValue.uuidString, forKey: Key.watchedFolderID)
            } else {
                defaults.removeObject(forKey: Key.watchedFolderID)
            }
        }
    }

    public var lastLaunchedVersion: String? {
        get {
            lock.lock(); defer { lock.unlock() }
            return defaults.string(forKey: Key.lastLaunchedVersion)
        }
        set {
            lock.lock(); defer { lock.unlock() }
            defaults.set(newValue, forKey: Key.lastLaunchedVersion)
        }
    }
}
