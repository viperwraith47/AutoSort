import SwiftUI
import AutoSortCore

struct ActivityView: View {
    @Bindable var model: AppModel
    @State private var isConfirmingClear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
        }
        .task { await model.refreshActivity() }
        .alert("Clear activity history?", isPresented: $isConfirmingClear) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) {
                Task { await model.clearActivity() }
            }
        } message: {
            Text("This removes the recorded routing attempts from this Mac. It does not affect any files.")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                SectionHeading(title: "Recent activity")
                Text("The last \(ActivityStore.defaultLimit) routing attempts. File contents are never recorded.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Refresh") {
                Task { await model.refreshActivity() }
            }
            Button("Clear…") { isConfirmingClear = true }
                .disabled(model.activity.isEmpty)
        }
        .padding(Layout.standard)
    }

    @ViewBuilder
    private var content: some View {
        if model.activity.isEmpty {
            EmptyState(
                symbol: "clock",
                title: "No activity yet",
                message: "When a new file arrives in the watched folder, its routing result appears here."
            )
            Spacer(minLength: 0)
        } else {
            List {
                ForEach(model.activity) { entry in
                    ActivityRow(entry: entry, onReveal: { model.revealInFinder(entry) })
                        .listRowSeparator(.visible)
                }
            }
            .listStyle(.inset)
        }
    }
}
