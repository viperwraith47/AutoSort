import AppKit
import SwiftUI

/// Owns the first-run window.
///
/// A menu-bar-only app has no window to inherit, and SwiftUI's `Window` scene
/// cannot be opened before the user has ever seen a menu, so the first-run
/// window is managed directly with AppKit.
@MainActor
final class OnboardingPresenter {
    private var window: NSWindow?

    var isPresenting: Bool { window != nil }

    func presentIfNeeded(model: AppModel) {
        guard !model.hasCompletedOnboarding else { return }
        present(model: model)
    }

    func present(model: AppModel) {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let root = OnboardingView(model: model, onFinish: { [weak self] in
            self?.dismiss()
        })
        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Set up AutoSort"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("AutoSortOnboarding")
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func dismiss() {
        window?.close()
        window = nil
    }
}
