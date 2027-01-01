import SwiftUI
import AutoSortCore

struct OnboardingView: View {
    @Bindable var model: AppModel
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShowingImport = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Layout.section) {
                    stepOne
                    stepTwo
                    stepThree
                    stepFour
                }
                .padding(Layout.section)
            }
            Divider()
            footer
        }
        .frame(width: Layout.onboardingWidth, height: 560)
        .presentedErrorAlert(model)
        .sheet(isPresented: $isShowingImport) {
            ImportPreviewView(model: model, isPresented: $isShowingImport)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Layout.unit) {
            Text("AutoSort")
                .font(.system(size: 18, weight: .semibold))
            Text("Moves new downloads into folders you choose, on this Mac only.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .padding(Layout.section)
    }

    private var stepOne: some View {
        StepBlock(number: 1, title: "How it works") {
            Text("AutoSort watches one folder. When a new file finishes arriving, it picks at most one matching rule and moves the file into that rule’s folder. Everything stays on this Mac: no account, no network, no cloud.")
        }
    }

    private var stepTwo: some View {
        StepBlock(number: 2, title: "Why folder access is needed") {
            VStack(alignment: .leading, spacing: Layout.tight) {
                Text("macOS only lets an app read and write folders you select yourself. AutoSort stores a permission bookmark for exactly the folders you pick — nothing wider, and no accessibility or full-disk access.")
                HStack(spacing: Layout.tight) {
                    Text(model.watchedFolder?.displayLabel ?? "No folder chosen yet")
                        .font(.system(size: 12))
                        .foregroundStyle(model.watchedFolder == nil ? .secondary : .primary)
                    Spacer()
                    Button(model.watchedFolder == nil ? "Choose Folder…" : "Change…") {
                        Task { _ = await model.chooseWatchedFolder() }
                    }
                    .disabled(model.isBusy)
                }
            }
        }
    }

    private var stepThree: some View {
        StepBlock(number: 3, title: "Create or import rules") {
            VStack(alignment: .leading, spacing: Layout.tight) {
                Text("A rule can match an app, a file type, a filename pattern, or any combination. You can add rules later in Settings, or bring in a rules file now. Imported rules stay disabled until you re-authorize their destination folders.")
                Button("Import Rules…") {
                    model.beginImport()
                    if model.pendingImport != nil { isShowingImport = true }
                }
            }
        }
    }

    private var stepFour: some View {
        StepBlock(number: 4, title: "What is left alone") {
            Text("Files that already exist stay where they are. Files that match no rule stay in the watched folder. Subfolders, packages, aliases, and hidden files are never moved. Nothing is ever overwritten.")
        }
    }

    private var footer: some View {
        HStack {
            Text(model.watchedFolder == nil
                 ? "Choose a folder to continue."
                 : "Nothing is moved until you press Start Monitoring.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Spacer()
            Button("Not Now") { onFinish() }
                .keyboardShortcut(.cancelAction)
            Button("Start Monitoring") {
                Task {
                    await model.completeOnboarding()
                    onFinish()
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(model.watchedFolder == nil || model.isBusy)
            .animation(reduceMotion ? nil : .default, value: model.isBusy)
        }
        .padding(Layout.standard)
    }
}

private struct StepBlock<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.standard) {
            Text("\(number)")
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 18, height: 18)
                .background(Color(nsColor: .underPageBackgroundColor))
                .clipShape(Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Layout.tight) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                content
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
