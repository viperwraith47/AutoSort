import Foundation
import AutoSortCore

/// What the menu bar shows.
///
/// Every state has a symbol *and* a label, so status is never conveyed by colour
/// alone.
enum MonitoringStatus: Equatable {
    case notConfigured
    case starting
    case running
    case paused
    case needsPermission
    case failed(String)

    var title: String {
        switch self {
        case .notConfigured: return "Not set up"
        case .starting: return "Starting…"
        case .running: return "Running"
        case .paused: return "Paused"
        case .needsPermission: return "Needs permission"
        case .failed: return "Error"
        }
    }

    var detail: String {
        switch self {
        case .notConfigured:
            return "Choose a folder to watch in Settings."
        case .starting:
            return "Reading the folder and starting the watcher."
        case .running:
            return "Watching for new files."
        case .paused:
            return "New files are left alone while paused."
        case .needsPermission:
            return "Folder access was lost. Re-select the folder to restore it."
        case .failed(let message):
            return message
        }
    }

    var symbolName: String {
        switch self {
        case .notConfigured: return "questionmark.circle"
        case .starting: return "clock"
        case .running: return "arrow.down.circle"
        case .paused: return "pause.circle"
        case .needsPermission: return "lock.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }

    var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    var needsAttention: Bool {
        switch self {
        case .needsPermission, .failed, .notConfigured: return true
        case .running, .paused, .starting: return false
        }
    }
}
