import AppKit
import SwiftUI
import AutoSortCore

@main
struct AutoSortApp: App {
    @NSApplicationDelegateAdaptor(AutoSortAppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("AutoSort", systemImage: AppEnvironment.model.status.symbolName) {
            MenuBarView(model: AppEnvironment.model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: AppEnvironment.model)
        }
    }
}

/// One model instance for the whole process, created on the main actor.
@MainActor
enum AppEnvironment {
    static let model: AppModel = AppModel(
        storageDirectory: AppModel.resolveStorageDirectory(),
        preferences: AppPreferences()
    )
    static let onboarding = OnboardingPresenter()
}

final class AutoSortAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Task { @MainActor in
            await AppEnvironment.model.bootstrap()
            AppEnvironment.onboarding.presentIfNeeded(model: AppEnvironment.model)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppEnvironment.model.shutdownForTermination()
        }
    }
}

