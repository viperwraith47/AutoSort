import SwiftUI
import AutoSortCore

struct MenuBarView: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            controls
            Divider()
            activitySection
            Divider()
            footer
        }
        .frame(width: Layout.menuWidth)
        .task {
            await model.refreshActivity()
            AppEnvironment.onboarding.presentIfNeeded(model: model)
        }
        .presentedErrorAlert(model)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Layout.tight) {
            HStack(spacing: Layout.tight) {
                Text("AutoSort")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                if model.isPaused {
                    Text("Paused")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            StatusBlock(status: model.status)
            if model.status.isRunning {
                Text("\(model.baselineCount) existing item(s) left untouched")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(Layout.standard)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            MenuAction(title: model.isPaused ? "Resume Monitoring" : "Pause Monitoring",
                       symbol: model.isPaused ? "play" : "pause") {
                Task { await model.togglePaused() }
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])

            MenuAction(title: "Scan Watched Folder Now", symbol: "arrow.clockwise") {
                Task { await model.requestRescan() }
            }
            .disabled(!model.status.isRunning)
            .keyboardShortcut("r", modifiers: [.command, .shift])

            MenuAction(title: "Set Up AutoSort…", symbol: "wand.and.stars") {
                AppEnvironment.onboarding.present(model: model)
            }
            MenuAction(title: "Settings…", symbol: "gearshape") {
                openSettings()
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",", modifiers: .command)
        }
        .padding(.vertical, Layout.unit)
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: Layout.tight) {
            HStack {
                SectionHeading(title: "Recent activity")
                Spacer()
                if !model.activity.isEmpty {
                    Button("See all") {
                        openSettings()
                        NSApp.activate(ignoringOtherApps: true)
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 10))
                }
            }
            if model.activity.isEmpty {
                Text("Nothing has been moved yet.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, Layout.tight)
            } else {
                ForEach(model.activity.prefix(4)) { entry in
                    ActivityRow(entry: entry, compact: true, onReveal: {
                        model.revealInFinder(entry)
                    })
                }
            }
        }
        .padding(Layout.standard)
    }

    private var footer: some View {
        MenuAction(title: "Quit AutoSort", symbol: "power") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
        .padding(.vertical, Layout.unit)
    }
}

private struct MenuAction: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Layout.standard) {
                Image(systemName: symbol)
                    .frame(width: 16)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 12))
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .padding(.horizontal, Layout.standard)
            .padding(.vertical, Layout.tight - 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
