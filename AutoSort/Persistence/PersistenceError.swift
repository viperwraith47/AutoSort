import Foundation

public enum PersistenceError: Error, Equatable, Sendable {
    case unsupportedSchemaVersion(found: Int, supported: Int)
    /// The file existed but could not be decoded. The original is left in place
    /// and, where possible, a timestamped copy is written beside it.
    case corruptDocument(fileName: String, backupFileName: String?, detail: String)
    case readFailed(fileName: String, detail: String)
    case writeFailed(fileName: String, detail: String)

    public var title: String {
        switch self {
        case .unsupportedSchemaVersion: return "Newer settings file"
        case .corruptDocument: return "Unreadable settings file"
        case .readFailed: return "Could not read settings"
        case .writeFailed: return "Could not save settings"
        }
    }

    public var message: String {
        switch self {
        case .unsupportedSchemaVersion(let found, let supported):
            return "A settings file uses version \(found) but this build supports version \(supported). Update AutoSort, or move the newer file aside."
        case .corruptDocument(let fileName, let backupFileName, let detail):
            var text = "\(fileName) could not be read (\(detail)). It has been left untouched"
            if let backupFileName {
                text += "; a copy was saved as \(backupFileName)"
            }
            return text + ". AutoSort will not replace it with empty settings."
        case .readFailed(let fileName, let detail):
            return "\(fileName) could not be opened (\(detail))."
        case .writeFailed(let fileName, let detail):
            return "\(fileName) could not be saved (\(detail))."
        }
    }
}
