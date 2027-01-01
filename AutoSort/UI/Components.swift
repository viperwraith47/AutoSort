import SwiftUI
import AutoSortCore

struct StatusBlock: View {
    let status: MonitoringStatus
    var compact = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.tight) {
            Image(systemName: status.symbolName)
                .font(.system(size: compact ? 12 : 14, weight: .semibold))
                .foregroundStyle(status.needsAttention ? Color.orange : Color.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Layout.unit / 2) {
                Text(status.title)
                    .font(.system(size: 13, weight: .semibold))
                if !compact {
                    Text(status.detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(status.title). \(status.detail)")
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: Layout.tight) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(Layout.section)
    }
}

struct LabelledRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.standard) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 120, alignment: .leading)
            content
                .font(.system(size: 12))
            Spacer(minLength: 0)
        }
    }
}

struct SectionHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .accessibilityAddTraits(.isHeader)
    }
}

struct PriorityExplanation: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Layout.unit) {
            Text("How AutoSort chooses a rule")
                .font(.system(size: 11, weight: .semibold))
            Text("Source-specific rules always beat Any App rules. If both are equally specific, the rule with more conditions wins. If they are still equal, the higher rule in the list wins.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Moving a rule up never lets a generic rule override a source-specific one.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Layout.tight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .underPageBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .combine)
    }
}

struct OutcomeBadge: View {
    let outcome: ActivityOutcome

    private var symbol: String {
        switch outcome {
        case .moved: return "checkmark.circle"
        case .leftInPlace: return "minus.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }

    private var tint: Color {
        switch outcome {
        case .moved: return .secondary
        case .leftInPlace: return .secondary
        case .failed: return .orange
        }
    }

    var body: some View {
        Label(outcome.shortLabel, systemImage: symbol)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(tint)
            .labelStyle(.titleAndIcon)
            .accessibilityLabel("Result: \(outcome.shortLabel)")
    }
}
