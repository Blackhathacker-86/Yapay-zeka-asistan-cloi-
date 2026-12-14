import SwiftUI
import WidgetKit

/// One tap to the add sheet; the medium size opens it with a category already picked.
struct QuickAddWidget: Widget {
    let kind = "KeseQuickAddWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotProvider()) { entry in
            QuickAddWidgetView(entry: entry)
                .keseWidgetBackground()
        }
        .configurationDisplayName("Hızlı ekle")
        .description("Tek dokunuşla harcama ekle. Orta boyda kategoriyi de seçersin.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

struct QuickAddWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var accent: Color {
        entry.snapshot.map { Color(hex: $0.accentHex) } ?? Color("AccentColor")
    }

    private var todayText: String? {
        guard let snapshot = entry.snapshot else { return nil }
        return "Bugün \(WidgetMoney.compact(snapshot.today(at: entry.date), code: snapshot.currencyCode))"
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                medium
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .bold))
                        .widgetAccentable()
                }
            default:
                small
            }
        }
        .widgetURL(DeepLink.add())
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                Circle().fill(accent)
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.black.opacity(0.8))
            }
            .frame(width: 46, height: 46)
            .widgetAccentable()

            Spacer(minLength: 0)

            Text("Harcama ekle")
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let todayText {
                Text(todayText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        let categories = Array((entry.snapshot?.quickCategories ?? WidgetSnapshot.defaultQuickCategories).prefix(4))

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Hızlı ekle")
                    .font(.headline)
                Spacer()
                if let todayText {
                    Text(todayText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 8) {
                ForEach(categories) { item in
                    Link(destination: DeepLink.add(category: item.name)) {
                        QuickCategoryButton(item: item)
                    }
                }
            }

            HStack(spacing: 8) {
                Link(destination: DeepLink.add()) {
                    pill("Harcama", icon: "minus", filled: true)
                }
                Link(destination: DeepLink.add(income: true)) {
                    pill("Gelir", icon: "plus", filled: false)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func pill(_ title: String, icon: String, filled: Bool) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(accent.opacity(filled ? 1 : 0.18), in: Capsule())
            .foregroundStyle(filled ? Color.black.opacity(0.8) : accent)
            .widgetAccentable()
    }
}

private struct QuickCategoryButton: View {
    let item: WidgetSnapshot.CategoryItem

    var body: some View {
        let color = Color(hex: item.colorHex)
        VStack(spacing: 4) {
            Image(systemName: item.icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .widgetAccentable()
            Text(item.name)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

#Preview("Küçük", as: .systemSmall) {
    QuickAddWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .placeholder)
}

#Preview("Orta", as: .systemMedium) {
    QuickAddWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .placeholder)
    SnapshotEntry(date: .now, snapshot: nil)
}
