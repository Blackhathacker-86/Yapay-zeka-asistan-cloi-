import Foundation
import SwiftData
import WidgetKit

/// Writes the widget snapshot to the App Group and asks WidgetKit to redraw.
/// Called after every database save, when the app goes to the background and after Siri adds a record.
enum WidgetSync {
    @MainActor
    static func refresh(context: ModelContext, now: Date = .now) {
        let start = now.startOfMonth
        let end = now.endOfMonth
        let monthDescriptor = FetchDescriptor<Record>(
            predicate: #Predicate<Record> { item in item.date >= start && item.date < end },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let monthRecords = (try? context.fetch(monthDescriptor)) ?? []

        var recentDescriptor = FetchDescriptor<Record>(
            predicate: #Predicate<Record> { item in item.date <= now },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        recentDescriptor.fetchLimit = 3
        let recentRecords = (try? context.fetch(recentDescriptor)) ?? []

        let categories = (try? context.fetch(FetchDescriptor<EntryCategory>(sortBy: [SortDescriptor(\.order)]))) ?? []

        var daily: [String: Double] = [:]
        for record in monthRecords where record.isExpense {
            daily[WidgetSnapshot.dayKey(record.date), default: 0] += record.amount
        }

        let top = monthRecords.categorySlices().prefix(4).map {
            WidgetSnapshot.CategoryItem(name: $0.name, icon: $0.icon, colorHex: $0.colorHex, total: $0.total)
        }

        let quick = categories
            .filter { $0.name != DefaultCategories.otherName }
            .prefix(4)
            .map { WidgetSnapshot.CategoryItem(name: $0.name, icon: $0.icon, colorHex: $0.colorHex, total: 0) }

        let recent = recentRecords.map { record in
            WidgetSnapshot.RecentItem(
                title: record.title,
                amount: record.amount,
                isExpense: record.isExpense,
                date: record.date,
                icon: record.isExpense ? (record.category?.icon ?? "questionmark.circle.fill") : "arrow.down.left",
                colorHex: record.isExpense ? (record.category?.colorHex ?? "#8E8E93") : "#5FD39B"
            )
        }

        let defaults = UserDefaults.standard
        let snapshot = WidgetSnapshot(
            generatedAt: now,
            monthStart: start,
            currencyCode: Money.currencyCode,
            accentHex: defaults.string(forKey: SettingsKey.accentHex) ?? Theme.defaultAccentHex,
            monthExpense: monthRecords.expenseTotal,
            monthIncome: monthRecords.incomeTotal,
            monthlyBudget: defaults.double(forKey: SettingsKey.monthlyBudget),
            dailyExpense: daily,
            topCategories: Array(top),
            quickCategories: quick.isEmpty ? WidgetSnapshot.defaultQuickCategories : Array(quick),
            recent: recent
        )

        // Skip the reload when nothing the widget shows has changed.
        let previous = WidgetSnapshot.load()
        var comparable = snapshot
        comparable.generatedAt = previous?.generatedAt ?? now
        guard previous != comparable else { return }

        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
