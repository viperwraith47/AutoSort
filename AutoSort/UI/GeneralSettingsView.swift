import SwiftUI
import AutoSortCore

struct GeneralSettingsView: View {
    @Bindable var model: AppModel
    @State private var isShowingImport = false
    @State private var isConfirmingStop = false

    var body: some View {
        Form {
            watchedFolderSection
            monitoringSection
            rulesFileSection
            privacySection
            aboutSection
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isShowingImport) {
            ImportPreviewView(model: model, isPresented: $isShowingImport)
        }
        .alert("Stop monitoring?", isPresented: $isConfirmingStop) {
            Button("Cancel", role: .cancel) {}
            Button("Stop", role: .destructive) {
                Task {
                    await model.stopMonitoring()
                    model.status = .notConfigured
                }
            }
        } message: {
            Text("New files will no longer be sorted until you start monitoring again. Files that arrived while stopped are not sorted later.")
        }
    }

    private var watchedFolderSection: some View {
        Section {
            LabelledRow(label: "Watched folder") {
                HStack(spacing: Layout.tight) {
                    Text(model.watchedFolder?.displayLabel ?? "None chosen")
                        .foregroundStyle(model.watchedFolder == nil ? .secondary : .primary)
                    Spacer()
                    Button("Choose…") {
                        Task { _ = await model.chooseWatchedFolder() }
                    }
                    .disabled(model.isBusy)
                }
            }
            Text("Only the direct contents of this folder are watched. Subfolders and existing files are never touched.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        } header: {
            SectionHeading(title: "Folder")
        }
    }

    private var monitoringSection: some View {
        Section {
            LabelledRow(label: "Status") {
                StatusBlock(status: model.status, compact: false)
            }
            LabelledRow(label: "Monitoring") {
                HStack(spacing: Layout.tight) {
                    Toggle("Paused", isOn: Binding(
                        get: { model.isPaused },
                        set: { newValue in Task { await model.setPaused(newValue) } }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    Spacer()
                    Button("Start") {
                        Task { await model.startMonitoring() }
                    }
                    .disabled(model.watchedFolder == nil)
                    Button("Stop…") { isConfirmingStop = true }
                        .disabled(!model.status.isRunning && model.status != .paused)
                }
            }
            LabelledRow(label: "Repair") {
                HStack(spacing: Layout.tight) {
                    Text("Re-grant access if the folder or its permission changed.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Repair Access…") {
                        Task { await model.repairWatchedFolder() }
                    }
                }
            }
        } header: {
            SectionHeading(title: "Monitoring")
        }
    }

    private var rulesFileSection: some View {
        Section {
            LabelledRow(label: "Portable rules") {
                HStack(spacing: Layout.tight) {
                    Button("Import…") { model.beginImport() }
                    Button("Export…") { model.exportRules() }
                    Spacer()
                }
            }
            Text("Exported files contain rule conditions, enabled state, order, and destination names. They never contain folder permissions, absolute paths, or activity history.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        } header: {
            SectionHeading(title: "Rules file")
        }
    }

    private var privacySection: some View {
        Section {
            Text("AutoSort runs entirely on this Mac. It has no network access, no account, no analytics, and no automatic updates. Files are only read to identify them and moved with a single atomic rename; nothing is copied off the disk or uploaded.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Limitations: only top-level files in one folder, only moves within one local disk, no undoing of moves, and readiness is detected by watching a file’s size and modification time settle — a producer that pauses mid-write can still be moved early.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } header: {
            SectionHeading(title: "Privacy and limits")
        }
    }

    private var aboutSection: some View {
        Section {
            LabelledRow(label: "Version") {
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0")
            }
            if let warning = model.persistenceWarning {
                Text(warning.message)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            SectionHeading(title: "About")
        }
    }
}
