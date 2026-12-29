import SwiftUI
import WidgetKit

/// "Bu ay": what was spent this month, the budget left and today's spending.
struct SummaryWidget: Widget {
    let kind = "KeseSummaryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotProvider()) { entry in
            SummaryWidgetView(entry: entry)
                .keseWidgetBackground()
        }
        .configurationDisplayName("Bu ay")
        .description("Bu ay ne kadar harcadığını, kalan bütçeni ve bugünkü harcamanı gösterir.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct SummaryWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemMedium:
                    SummaryMediumView(snapshot: snapshot, date: entry.date)
                case .accessoryCircular:
                    SummaryCircularView(snapshot: snapshot, date: entry.date)
                case .accessoryRectangular:
                    SummaryRectangularView(snapshot: snapshot, date: entry.date)
                case .accessoryInline:
                    Label("Bu ay \(WidgetMoney.compact(snapshot.spent(at: entry.date), code: snapshot.currencyCode))",
                          systemImage: "chart.pie.fill")
                default:
                    SummarySmallView(snapshot: snapshot, date: entry.date)
                }
            } else if family.isAccessory {
                AccessoryEmptyView()
            } else {
                WidgetEmptyView()
            }
        }
        .widgetURL(DeepLink.summary)
    }
}

// MARK: - Home Screen

/// The left column of both Home Screen sizes.
private struct MonthTotalView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    private var accent: Color { Color(hex: snapshot.accentHex) }
    private var code: String { snapshot.currencyCode }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(DateText.monthYear(date).capitalizedFirst)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            Text(WidgetMoney.compact(snapshot.spent(at: date), code: code))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .contentTransition(.numericText())
            Text("harcandı")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            if let ratio = snapshot.budgetRatio(at: date), let left = snapshot.budgetLeft(at: date) {
                WidgetBudgetBar(ratio: ratio, accent: accent)
                Text(WidgetMoney.leftText(left, code: code))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(left >= 0 ? Color.secondary : Color.red)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text("Bugün \(WidgetMoney.compact(snapshot.today(at: date), code: code))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct SummarySmallView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        MonthTotalView(snapshot: snapshot, date: date)
    }
}

struct SummaryMediumView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    private var accent: Color { Color(hex: snapshot.accentHex) }
    private var code: String { snapshot.currencyCode }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            MonthTotalView(snapshot: snapshot, date: date)

            VStack(alignment: .leading, spacing: 7) {
                let categories = snapshot.categories(at: date)
                let spent = max(snapshot.spent(at: date), 1)

                if categories.isEmpty {
                    Text("Bu ay henüz harcama yok.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(categories.prefix(3)) { item in
                        CategoryLine(item: item, share: item.total / spent, code: code)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text("Bugün \(WidgetMoney.compact(snapshot.today(at: date), code: code))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Link(destination: DeepLink.add()) {
                        Label("Ekle", systemImage: "plus")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(accent.opacity(0.2), in: Capsule())
                            .foregroundStyle(accent)
                            .widgetAccentable()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

private struct CategoryLine: View {
    let item: WidgetSnapshot.CategoryItem
    let share: Double
    let code: String

    var body: some View {
        let color = Color(hex: item.colorHex)
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: item.icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 14)
                Text(item.name)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(WidgetMoney.compact(item.total, code: code))
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, proxy.size.width * min(max(share, 0), 1)))
                }
            }
            .frame(height: 4)
        }
    }
}

// MARK: - Lock Screen

struct SummaryCircularView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        if let ratio = snapshot.budgetRatio(at: date) {
            Gauge(value: min(max(ratio, 0), 1)) {
                Text("Bütçe")
            } currentValueLabel: {
                Text(Money.percent(ratio))
                    .minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(ratio >= 1 ? Color.red : Color(hex: snapshot.accentHex))
            .widgetAccentable()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text("Bu ay")
                        .font(.system(size: 9, weight: .medium))
                    Text(WidgetMoney.compact(snapshot.spent(at: date), code: snapshot.currencyCode))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.45)
                        .lineLimit(1)
                        .widgetAccentable()
                }
                .padding(4)
            }
        }
    }
}

struct SummaryRectangularView: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        let code = snapshot.currencyCode
        VStack(alignment: .leading, spacing: 1) {
            Text("Bu ay harcanan")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(WidgetMoney.compact(snapshot.spent(at: date), code: code))
                .font(.system(.headline, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            if let left = snapshot.budgetLeft(at: date) {
                Text(WidgetMoney.leftText(left, code: code))
                    .font(.caption2)
                    .lineLimit(1)
            } else {
                Text("Bugün \(WidgetMoney.compact(snapshot.today(at: date), code: code))")
                    .font(.caption2)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AccessoryEmptyView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("Kese'yi aç")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("Kese").font(.headline)
                Text("Uygulamayı bir kez aç").font(.caption2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "chart.pie.fill").font(.title3)
            }
        }
    }
}

#Preview("Küçük", as: .systemSmall) {
    SummaryWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .placeholder)
    SnapshotEntry(date: .now, snapshot: nil)
}

#Preview("Orta", as: .systemMedium) {
    SummaryWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .placeholder)
}

#Preview("Kilit ekranı", as: .accessoryRectangular) {
    SummaryWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .placeholder)
}
