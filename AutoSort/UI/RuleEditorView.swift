import SwiftUI
import AutoSortCore

struct RuleEditorView: View {
    @Bindable var model: AppModel
    let existingRule: Rule
    let isNew: Bool

    @Environment(\.dismiss) private var dismiss

    @State private var source: SourcePredicate
    @State private var typeMode: TypeMode
    @State private var extensionText: String
    @State private var uniformTypeIdentifier: String
    @State private var globText: String
    @State private var isEnabled: Bool
    @State private var destination: FolderReference?
    @State private var isPickingDestination = false

    enum TypeMode: String, CaseIterable, Identifiable {
        case any
        case fileExtension
        case uniformType

        var id: String { rawValue }
        var title: String {
            switch self {
            case .any: return "Any type"
            case .fileExtension: return "Extension"
            case .uniformType: return "Kind of file"
            }
        }
    }

    struct TypeChoice: Identifiable, Hashable {
        let identifier: String
        let label: String
        var id: String { identifier }
    }

    private static let commonTypes: [TypeChoice] = [
        TypeChoice(identifier: "public.pdf", label: "PDF"),
        TypeChoice(identifier: "public.png", label: "PNG image"),
        TypeChoice(identifier: "public.jpeg", label: "JPEG image"),
        TypeChoice(identifier: "public.heic", label: "HEIC image"),
        TypeChoice(identifier: "public.image", label: "Any image"),
        TypeChoice(identifier: "com.compuserve.gif", label: "GIF image"),
        TypeChoice(identifier: "public.movie", label: "Any video"),
        TypeChoice(identifier: "public.mpeg-4", label: "MPEG-4 video"),
        TypeChoice(identifier: "public.audio", label: "Any audio"),
        TypeChoice(identifier: "public.zip-archive", label: "ZIP archive"),
        TypeChoice(identifier: "public.plain-text", label: "Plain text"),
        TypeChoice(identifier: "public.comma-separated-values-text", label: "CSV"),
        TypeChoice(identifier: "com.adobe.rtf", label: "Rich text"),
        TypeChoice(identifier: "org.openxmlformats.wordprocessingml.document", label: "Word document"),
        TypeChoice(identifier: "org.openxmlformats.spreadsheetml.sheet", label: "Excel workbook"),
        TypeChoice(identifier: "public.spreadsheet", label: "Any spreadsheet"),
        TypeChoice(identifier: "public.presentation", label: "Any presentation")
    ]

    init(model: AppModel, existingRule: Rule, isNew: Bool) {
        self.model = model
        self.existingRule = existingRule
        self.isNew = isNew

        _source = State(initialValue: existingRule.source)
        _isEnabled = State(initialValue: existingRule.isEnabled)
        _globText = State(initialValue: existingRule.filenameGlob ?? "")
        _destination = State(initialValue: existingRule.destination.displayLabel == "No destination"
            ? nil
            : existingRule.destination)

        switch existingRule.fileType {
        case .any:
            _typeMode = State(initialValue: .any)
            _extensionText = State(initialValue: "")
            _uniformTypeIdentifier = State(initialValue: "public.pdf")
        case .fileExtension(let ext):
            _typeMode = State(initialValue: .fileExtension)
            _extensionText = State(initialValue: ext)
            _uniformTypeIdentifier = State(initialValue: "public.pdf")
        case .uniformType(let identifier):
            _typeMode = State(initialValue: .uniformType)
            _extensionText = State(initialValue: "")
            _uniformTypeIdentifier = State(initialValue: identifier)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            Form {
                sourceSection
                typeSection
                nameSection
                destinationSection
                summarySection
            }
            .formStyle(.grouped)
            Divider()
            footer
        }
        .frame(width: 520, height: 560)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(isNew ? "New Rule" : "Edit Rule")
                .font(.system(size: 14, weight: .semibold))
            Text("Conditions are combined: a file must satisfy every condition you set.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(Layout.standard)
    }

    private var sourceSection: some View {
        Section {
            Picker("Source", selection: $source) {
                Text(SourcePredicate.anyApp.displayName).tag(SourcePredicate.anyApp)
                ForEach(SupportedSource.allCases, id: \.self) { source in
                    Text(source.displayName).tag(SourcePredicate.specific(source))
                }
            }
            Text("Source comes from the file’s quarantine metadata. When that metadata is missing or unrecognized the source is Unknown, and only Any App rules can match.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        } header: {
            SectionHeading(title: "Which app")
        }
    }

    private var typeSection: some View {
        Section {
            Picker("Type", selection: $typeMode) {
                ForEach(TypeMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            switch typeMode {
            case .any:
                Text("Matches any file type.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            case .fileExtension:
                TextField("Extension, for example pdf", text: $extensionText)
                    .textFieldStyle(.roundedBorder)
                if !extensionText.isEmpty, normalizedExtension == nil {
                    Text("Enter letters, digits, or hyphens only.")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                }
            case .uniformType:
                Picker("Kind", selection: $uniformTypeIdentifier) {
                    ForEach(Self.commonTypes) { type in
                        Text(type.label).tag(type.identifier)
                    }
                }
            }
        } header: {
            SectionHeading(title: "File type")
        }
    }

    private var nameSection: some View {
        Section {
            TextField("Filename pattern, for example invoice-*.pdf", text: $globText)
                .textFieldStyle(.roundedBorder)
            Text("Optional. Matches the whole filename, ignoring case. * matches anything, ? matches one character. Leave empty to match any name.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            if let globError {
                Text(globError)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        } header: {
            SectionHeading(title: "Filename")
        }
    }

    private var destinationSection: some View {
        Section {
            HStack(spacing: Layout.standard) {
                Text(destination?.displayLabel ?? "No destination chosen")
                    .font(.system(size: 12))
                    .foregroundStyle(destination == nil ? .secondary : .primary)
                Spacer()
                Button(isPickingDestination ? "Choosing…" : "Choose…") {
                    isPickingDestination = true
                    Task {
                        if let picked = await model.pickDestinationFolder() {
                            destination = picked
                        }
                        isPickingDestination = false
                    }
                }
                .disabled(isPickingDestination)
            }
        } header: {
            SectionHeading(title: "Destination")
        } footer: {
            Text("The destination must be on the same local disk as the watched folder and outside it.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    private var summarySection: some View {
        Section {
            Toggle("Rule is enabled", isOn: $isEnabled)
            Text(previewSummary)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(source.isSpecific ? "Source specific" : "Any App") · \(specificity) condition(s) set")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        } header: {
            SectionHeading(title: "Summary")
        }
    }

    private var footer: some View {
        HStack {
            if isNew {
                Text("New rules are added to the end of the list.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Save") { save() }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
        }
        .padding(Layout.standard)
    }

    // MARK: Derived values

    private var normalizedExtension: String? {
        FileTypePredicate.normalizedExtension(extensionText)
    }

    private var effectiveFileType: FileTypePredicate {
        switch typeMode {
        case .any:
            return .any
        case .fileExtension:
            guard let normalizedExtension else { return .any }
            return .fileExtension(normalizedExtension)
        case .uniformType:
            return .uniformType(identifier: uniformTypeIdentifier)
        }
    }

    private var trimmedGlob: String? {
        let trimmed = globText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private var globError: String? {
        guard let trimmedGlob else { return nil }
        do {
            _ = try Glob(trimmedGlob)
            return nil
        } catch let reason as Glob.InvalidReason {
            switch reason {
            case .containsPathSeparator: return "Patterns cannot contain “/”."
            case .containsNull: return "Patterns cannot contain a null character."
            case .emptyPattern: return "Pattern is empty."
            case .tooLong: return "Pattern is too long."
            }
        } catch {
            return "Pattern is invalid."
        }
    }

    private var specificity: Int {
        var count = 0
        if source.isSpecific { count += 1 }
        if typeMode != .any { count += 1 }
        if trimmedGlob != nil { count += 1 }
        return count
    }

    private var previewSummary: String {
        var parts: [String] = [source.displayName]
        if typeMode != .any { parts.append(effectiveFileType.displayName) }
        if let trimmedGlob { parts.append(trimmedGlob) }
        let condition = parts.joined(separator: " · ")
        let target = destination?.displayLabel ?? "a destination you still need to choose"
        return "Move files matching \(condition) to \(target)."
    }

    private var canSave: Bool {
        guard destination != nil else { return false }
        if globError != nil { return false }
        if typeMode == .fileExtension, normalizedExtension == nil { return false }
        return true
    }

    private func save() {
        guard let destination else { return }
        let rule = Rule(
            id: existingRule.id,
            isEnabled: isEnabled,
            source: source,
            fileType: effectiveFileType,
            filenameGlob: trimmedGlob,
            destination: destination
        )
        Task {
            if isNew {
                await model.addRule(rule)
            } else {
                await model.updateRule(rule)
            }
            dismiss()
        }
    }
}
