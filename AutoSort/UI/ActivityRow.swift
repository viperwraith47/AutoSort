import SwiftUI
import AutoSortCore

struct ActivityRow: View {
    let entry: ActivityEntry
    var compact = false
    var onReveal: (() -> Void)?

    private var timeText: String {
        entry.timestamp.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.tight) {
            Image(systemName: iconName)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 14)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.fileName)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if compact {
                    Text("\(entry.source.displayName) · \(entry.outcome.shortLabel)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: Layout.unit)
            VStack(alignment: .trailing, spacing: 2) {
                Text(timeText)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                if !compact {
                    OutcomeBadge(outcome: entry.outcome)
                }
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .contextMenu {
            if let onReveal, entry.resolvableFileName != nil {
                Button("Reveal in Finder", action: onReveal)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
    }

    private var iconName: String {
        switch entry.outcome {
        case .moved: return "arrow.right"
        case .leftInPlace: return "minus"
        case .failed: return "exclamationmark.triangle"
        }
    }

    private var subtitle: String {
        switch entry.outcome {
        case .moved(let finalName):
            let destination = entry.destinationLabel ?? "destination"
            return finalName == entry.fileName
                ? "\(entry.source.displayName) → \(destination)"
                : "\(entry.source.displayName) → \(destination) as “\(finalName)”"
        case .leftInPlace(let reason):
            return reason.message
        case .failed(let failure):
            return failure.message
        }
    }

    private var accessibilityDescription: String {
        "\(entry.fileName), from \(entry.source.displayName), \(entry.outcome.shortLabel). \(subtitle). At \(timeText)."
    }
}
