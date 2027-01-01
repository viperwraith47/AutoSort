import SwiftUI
import AutoSortCore

struct RulesView: View {
    @Bindable var model: AppModel
    @State private var editorTarget: RuleEditorTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .sheet(item: $editorTarget) { target in
            RuleEditorView(model: model, existingRule: target.rule, isNew: target.isNew)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                SectionHeading(title: "Rules")
                Text("New files are matched top to bottom, with source-specific rules always first.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                editorTarget = RuleEditorTarget(rule: Rule(destination: FolderReference(displayLabel: "No destination")), isNew: true)
            } label: {
                Label("Add Rule", systemImage: "plus")
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(model.watchedFolder == nil)
            .help(model.watchedFolder == nil ? "Choose a watched folder first" : "Create a new rule")
        }
        .padding(Layout.standard)
    }

    @ViewBuilder
    private var content: some View {
        if model.rules.isEmpty {
            EmptyState(
                symbol: "list.bullet.rectangle",
                title: "No rules yet",
                message: "Add a rule to describe which new files should move, and where they should go. Files that match nothing stay in the watched folder."
            )
            Spacer(minLength: 0)
        } else {
            List {
                ForEach(model.rules) { rule in
                    RuleRow(rule: rule, index: model.rules.firstIndex(where: { $0.id == rule.id }) ?? 0, onToggle: { enabled in
                        Task { await model.setRuleEnabled(rule.id, isEnabled: enabled) }
                    }, onEdit: {
                        editorTarget = RuleEditorTarget(rule: rule, isNew: false)
                    })
                }
                .onMove { source, destination in
                    Task { await model.moveRules(from: source, to: destination) }
                }
                .onDelete { offsets in
                    Task { await model.deleteRules(at: offsets) }
                }
            }
            .listStyle(.inset)
        }
    }

    private var footer: some View {
        PriorityExplanation()
            .padding(Layout.standard)
    }
}

struct RuleEditorTarget: Identifiable {
    let id = UUID()
    var rule: Rule
    var isNew: Bool
}

private struct RuleRow: View {
    let rule: Rule
    let index: Int
    let onToggle: (Bool) -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Layout.standard) {
            Toggle("", isOn: Binding(get: { rule.isEnabled }, set: onToggle))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .accessibilityLabel("Enable rule \(index + 1)")

            VStack(alignment: .leading, spacing: 2) {
                Text(rule.summary)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(rule.isEnabled ? .primary : .secondary)
                    .lineLimit(1)
                HStack(spacing: Layout.unit) {
                    Text("→")
                        .foregroundStyle(.secondary)
                    Text(rule.destination.displayLabel)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(rule.priorityDescription)
                        .foregroundStyle(.tertiary)
                }
                .font(.system(size: 10))
                .lineLimit(1)
                if !rule.isValid {
                    Text("This rule has an invalid filename pattern and will never match.")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                }
            }

            Spacer(minLength: Layout.unit)

            Button("Edit", action: onEdit)
                .buttonStyle(.link)
                .font(.system(size: 11))
                .accessibilityLabel("Edit rule \(index + 1)")
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onEdit)
        .contextMenu {
            Button("Edit…", action: onEdit)
        }
        .accessibilityElement(children: .contain)
    }
}
