import Foundation
import SwiftUI

// MARK: - Sums and filters

extension Array where Element == Record {
    func between(_ start: Date, _ end: Date) -> [Record] {
        filter { $0.date >= start && $0.date < end }
    }

    func inMonth(_ month: Date) -> [Record] {
        between(month.startOfMonth, month.endOfMonth)
    }

    var expenses: [Record] { filter(\.isExpense) }
    var incomes: [Record] { filter { !$0.isExpense } }

    var total: Double { reduce(0) { $0 + $1.amount } }
    var expenseTotal: Double { expenses.total }
    var incomeTotal: Double { incomes.total }

    /// Expenses of this list grouped by category, largest first.
    func categorySlices() -> [CategorySlice] {
        let grouped = Dictionary(grouping: expenses) { $0.category?.uid.uuidString ?? "none" }
        return grouped.map { key, records in
            let category = records.first?.category
            return CategorySlice(
                id: key,
                name: category?.name ?? "Kategorisiz",
                icon: category?.icon ?? "questionmark.circle.fill",
                colorHex: category?.colorHex ?? "#8E8E93",
                total: records.total,
                budget: category?.monthlyBudget ?? 0,
                count: records.count
            )
        }
        .sorted { $0.total > $1.total }
    }
}

struct CategorySlice: Identifiable {
    let id: String
    let name: String
    let icon: String
    let colorHex: String
    let total: Double
    let budget: Double
    let count: Int

    var color: Color { Color(hex: colorHex) }
}

// MARK: - Insights

struct Insight: Identifiable {
    enum Tone { case good, bad, neutral }

    let id = UUID()
    let icon: String
    let text: String
    let tone: Tone
}

enum InsightEngine {
    static func insights(records: [Record], month: Date, monthlyBudget: Double, now: Date = .now) -> [Insight] {
        var result: [Insight] = []
        let calendar = Calendar.current
        let isCurrentMonth = month.isSameMonth(as: now)
        let monthExpenses = records.inMonth(month).expenses
        let spent = monthExpenses.total
        guard spent > 0 else { return result }

        // 1) Compared with the same period last month.
        let dayLimit = isCurrentMonth ? calendar.component(.day, from: now) : 31
        let previous = records.inMonth(month.adding(months: -1)).expenses
            .filter { calendar.component(.day, from: $0.date) <= dayLimit }
            .total
        if previous > 0 {
            let change = (spent - previous) / previous
            if abs(change) >= 0.05 {
                let less = change < 0
                result.append(Insight(
                    icon: less ? "arrow.down.right.circle.fill" : "arrow.up.right.circle.fill",
                    text: "Geçen ayın aynı dönemine göre \(Money.percent(abs(change))) daha \(less ? "az" : "fazla") harcadın.",
                    tone: less ? .good : .bad
                ))
            }
        }

        // 2) Month-end forecast.
        if isCurrentMonth {
            let day = calendar.component(.day, from: now)
            let length = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
            if day >= 3 {
                let forecast = (spent / Double(day) * Double(length)).rounded()
                var text = "Bu hızla ay sonunda yaklaşık \(Money.format(forecast)) harcamış olacaksın."
                var tone = Insight.Tone.neutral
                if monthlyBudget > 0 {
                    if forecast > monthlyBudget {
                        text += " Bütçeni \(Money.format(forecast - monthlyBudget)) aşabilirsin."
                        tone = .bad
                    } else {
                        text += " Bütçenin içinde kalıyorsun."
                        tone = .good
                    }
                }
                result.append(Insight(icon: "chart.line.uptrend.xyaxis.circle.fill", text: text, tone: tone))
            }
        }

        // 3) A category running hot this week compared with the previous four weeks.
        if isCurrentMonth, let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start {
            let fourWeeksAgo = weekStart.adding(days: -28)
            let thisWeek = records.between(weekStart, now.adding(days: 1)).expenses
            let before = records.between(fourWeeksAgo, weekStart).expenses
            let beforeByCategory = Dictionary(grouping: before) { $0.category?.name ?? "Kategorisiz" }
            var hottest: (name: String, ratio: Double)?
            for (name, items) in Dictionary(grouping: thisWeek, by: { $0.category?.name ?? "Kategorisiz" }) {
                let weeklyAverage = (beforeByCategory[name]?.total ?? 0) / 4
                guard weeklyAverage > 0 else { continue }
                let ratio = items.total / weeklyAverage - 1
                if ratio >= 0.3, ratio > (hottest?.ratio ?? 0) {
                    hottest = (name, ratio)
                }
            }
            if let hottest {
                result.append(Insight(
                    icon: "flame.fill",
                    text: "Bu hafta \(hottest.name) harcaman normalin \(Money.percent(hottest.ratio)) üstünde.",
                    tone: .bad
                ))
            }
        }

        // 4) Biggest category.
        if let top = monthExpenses.categorySlices().first {
            result.append(Insight(
                icon: "crown.fill",
                text: "En büyük kalem: \(top.name) — \(Money.format(top.total)) (\(Money.percent(top.total / spent))).",
                tone: .neutral
            ))
        }

        return result
    }
}

// MARK: - Challenges

enum ChallengeStatus {
    case active, succeeded, failed

    var title: String {
        switch self {
        case .active: return "Devam ediyor"
        case .succeeded: return "Başarıldı"
        case .failed: return "Kaçırıldı"
        }
    }
}

extension Challenge {
    func spent(in records: [Record]) -> Double {
        records
            .between(start, endDate)
            .expenses
            .filter { categoryID == nil || $0.category?.uid == categoryID }
            .total
    }

    func status(records: [Record], now: Date = .now) -> ChallengeStatus {
        if spent(in: records) > limitAmount + 0.001 { return .failed }
        return now >= endDate ? .succeeded : .active
    }

    func progress(now: Date = .now) -> Double {
        let total = endDate.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }

    func daysLeft(now: Date = .now) -> Int {
        max(Calendar.current.dateComponents([.day], from: now.startOfDay, to: endDate).day ?? 0, 0)
    }
}
