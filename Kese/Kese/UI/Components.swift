import SwiftUI
import UIKit

// MARK: - Labels

struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(TextNormalizer.upper(text))
            .font(.footnote.weight(.semibold))
            .tracking(1.1)
            .foregroundStyle(.secondary)
    }
}

struct ProBadge: View {
    var text = "PRO"

    var body: some View {
        Text(text)
            .font(.caption2.weight(.heavy))
            .tracking(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(.tint.opacity(0.18)))
            .foregroundStyle(.tint)
    }
}

// MARK: - Chips

struct Chip: View {
    let title: String
    var icon: String?
    var iconColor: Color?
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.subheadline)
                        .foregroundStyle(isSelected ? Color.black.opacity(0.85) : (iconColor ?? Color.secondary))
                }
                Text(title)
                    .lineLimit(1)
            }
            .font(.body.weight(.medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .foregroundStyle(isSelected ? Color.black.opacity(0.88) : Color.primary)
            .background {
                if isSelected {
                    Capsule().fill(.tint)
                } else {
                    Capsule().fill(Color.cardBackground)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
    }
}

/// Lays out children left-to-right and wraps to new lines (category chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }

        let width = (proposal.width.map { $0.isFinite ? $0 : widest }) ?? widest
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Icons and rows

struct CategoryIcon: View {
    let icon: String
    let color: Color
    var size: CGFloat = 40

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(color.opacity(0.18))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: icon)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(color)
            )
    }
}

struct RecordRow: View {
    let record: Record
    var showDate = false

    var body: some View {
        HStack(spacing: 12) {
            if record.isExpense {
                CategoryIcon(icon: record.category?.icon ?? "questionmark.circle.fill", color: record.category?.color ?? .gray)
            } else {
                CategoryIcon(icon: "arrow.down.left", color: Theme.positive)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(record.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text((record.isExpense ? "−" : "+") + Money.format(record.amount))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(record.isExpense ? Color.primary : Theme.positive)
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        var parts: [String] = []
        if record.isExpense, !record.note.isEmpty, let name = record.category?.name {
            parts.append(name)
        }
        parts.append(showDate ? "\(DateText.short(record.date)) \(DateText.time(record.date))" : DateText.time(record.date))
        if record.isInstallment {
            parts.append("Taksit \(record.installmentIndex)/\(record.installmentTotal)")
        }
        if let method = record.paymentMethod {
            parts.append(method.title)
        }
        if record.recurringID != nil {
            parts.append("Sabit")
        }
        return parts.joined(separator: " · ")
    }
}

/// Progress bar that turns orange near the limit and red over it.
struct BudgetBar: View {
    let spent: Double
    let budget: Double
    var color: Color?
    var height: CGFloat = 8

    private var ratio: Double { budget > 0 ? spent / budget : 0 }

    private var barColor: Color {
        if ratio >= 1 { return Theme.negative }
        if ratio >= 0.8 { return .orange }
        return color ?? Theme.positive
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.chipBackground)
                Capsule()
                    .fill(barColor)
                    .frame(width: max(proxy.size.width * min(ratio, 1), ratio > 0 ? height : 0))
            }
        }
        .frame(height: height)
        .animation(.snappy, value: ratio)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    var message: String?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 20)
    }
}

/// A settings-style navigation row with a coloured icon tile.
struct MenuRow: View {
    let icon: String
    let title: String
    var subtitle: String?
    var trailing: String?
    var pro = false
    var iconColor: Color?

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let iconColor {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(iconColor.opacity(0.16))
                        .overlay(
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(iconColor)
                        )
                } else {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(.tint.opacity(0.16))
                        .overlay(
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.tint)
                        )
                }
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if pro {
                ProBadge()
            } else if let trailing {
                Text(trailing)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Sharing

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
