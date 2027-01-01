import AppKit
import AutoSortCore

/// Thin wrapper so every folder comes from a real system panel. A typed-in path
/// is never treated as authorization.
@MainActor
enum FolderPicker {
    static func chooseDirectory(
        title: String,
        message: String,
        prompt: String
    ) -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.message = message
        panel.prompt = prompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.resolvesAliases = true
        panel.showsHiddenFiles = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseJSONFile(title: String, message: String, prompt: String) -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.message = message
        panel.prompt = prompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func saveJSONFile(title: String, message: String, defaultName: String) -> URL? {
        let panel = NSSavePanel()
        panel.title = title
        panel.message = message
        panel.nameFieldStringValue = defaultName
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }
}
