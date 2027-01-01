import Foundation
import AutoSortCore

struct PresentedError: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var message: String
    var recovery: String?

    init(title: String, message: String, recovery: String? = nil) {
        self.title = title
        self.message = message
        self.recovery = recovery
    }

    init(_ error: PersistenceError) {
        self.title = error.title
        self.message = error.message
        self.recovery = nil
    }

    init(_ error: FolderAccessError) {
        self.title = "Folder access"
        self.message = error.message
        self.recovery = "Select the folder again to grant access."
    }
}
