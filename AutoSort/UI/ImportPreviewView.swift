import SwiftUI
import AutoSortCore

struct ImportPreviewView: View {
    @Bindable var model: AppModel
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if let pending = model.pendingImport {
                content(pending)
            } else {
                EmptyState(
                    symbol: "doc.badge.plus",
                    title: "No file chosen",
                    message: "Use Import… in Settings to review a rules file before adding it."
                )
            }
            Divider()
            footer
        }
        .frame(width: 560, height: 520)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Import rules")
                .font(.system(size: 14, weight: .semibold))
            Text("Review what will be added. Nothing changes until you press Import.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(Layout.standard)
    }

    private func content(_ pending: AppModel.PendingImport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            destinations(pending)
            Divider()
            rules(pending)
        }
    }

    private func destinations(_ pending: AppModel.PendingImport) -> some View {
        VStack(alignment: .leading, spacing: Layout.tight) {
            SectionHeading(title: "Destinations to authorize")
            ForEach(pending.plan.requiredDestinationLabels, id: \.self) { label in
                HStack(spacing: Layout.tight) {
                    if pending.authorizedDestinations[label] != nil {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: "circle.dashed")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    Text(label)
                        .font(.system(size: 12))
                    Spacer()
                    Button(pending.authorizedDestinations[label] == nil ? "Choose…" : "Change…") {
                        Task { await model.authorizeImportDestination(label: label) }
                    }
                }
            }
            Text("Imported rules are disabled until their destination is authorized. Rules whose destination you skip are not imported.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Layout.standard)
    }

    private func rules(_ pending: AppModel.PendingImport) -> some View {
        VStack(alignment: .leading, spacing: Layout.tight) {
            SectionHeading(title: "Rules in this file")
            List {
                ForEach(pending.plan.candidates) { candidate in
                    HStack(alignment: .firstTextBaseline, spacing: Layout.tight) {
                        Image(systemName: candidate.intendedEnabled ? "checkmark.circle" : "pause.circle")
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(candidate.intendedEnabled ? "Enabled" : "Disabled")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(candidate.previewRule.summary)
                                .font(.system(size: 12, weight: .medium))
                            Text("→ \(candidate.destinationLabel)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            }
            .listStyle(.inset)
        }
        .padding(Layout.standard)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Cancel") {
                model.cancelImport()
                isPresented = false
            }
            .keyboardShortcut(.cancelAction)
            Button("Import") {
                Task {
                    await model.commitImport()
                    isPresented = false
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(model.pendingImport == nil)
        }
        .padding(Layout.standard)
    }
}
