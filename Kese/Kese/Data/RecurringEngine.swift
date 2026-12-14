import Foundation
import SwiftData

/// Posts recurring payments and incomes (rent, bills, subscriptions, salary) as records
/// once their day of the month arrives. Safe to call as often as needed.
enum RecurringEngine {
    @discardableResult
    static func run(context: ModelContext, now: Date = .now) -> Int {
        guard let items = try? context.fetch(FetchDescriptor<RecurringItem>()), !items.isEmpty else { return 0 }
        let categories = (try? context.fetch(FetchDescriptor<EntryCategory>())) ?? []
        let calendar = Calendar.current
        let today = now.startOfDay
        var posted = 0
        var changed = false

        for item in items where item.isActive && item.amount > 0 {
            var cursor: Date
            if let last = Date.fromPeriodKey(item.lastPostedPeriod) {
                cursor = last.adding(months: 1)
            } else {
                cursor = item.startDate.startOfMonth
            }

            while cursor <= now.startOfMonth {
                guard let due = dueDate(for: item, inMonth: cursor) else { break }
                if due > today { break }

                if due >= item.startDate.startOfDay {
                    let category: EntryCategory? = item.kind == .expense
                        ? categories.first(where: { $0.uid == item.categoryID })
                        : nil
                    let postDate = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: due) ?? due
                    let record = Record(amount: item.amount, kind: item.kind, date: postDate, note: item.title, category: category)
                    record.recurringID = item.uid
                    context.insert(record)
                    posted += 1
                }

                item.lastPostedPeriod = cursor.periodKey
                changed = true
                cursor = cursor.adding(months: 1)
            }
        }

        if changed { try? context.save() }
        return posted
    }

    /// The day this item is due in the given month (day clamped to the month length).
    static func dueDate(for item: RecurringItem, inMonth month: Date) -> Date? {
        let calendar = Calendar.current
        let start = month.startOfMonth
        let length = calendar.range(of: .day, in: .month, for: start)?.count ?? 28
        let day = min(max(item.dayOfMonth, 1), length)
        return calendar.date(byAdding: .day, value: day - 1, to: start)
    }

    /// Next upcoming due date, for display.
    static func nextDueDate(for item: RecurringItem, now: Date = .now) -> Date? {
        guard let thisMonth = dueDate(for: item, inMonth: now) else { return nil }
        if thisMonth >= now.startOfDay, item.lastPostedPeriod != now.periodKey {
            return thisMonth
        }
        return dueDate(for: item, inMonth: now.adding(months: 1))
    }
}
