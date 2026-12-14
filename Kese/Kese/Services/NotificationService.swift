import Foundation
import SwiftData
import UserNotifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    private enum ID {
        static let evening = "kese.evening"
        static let weekly = "kese.weekly"
        static let monthly = "kese.monthly"
    }

    func configure() {
        center.delegate = self
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    // MARK: Scheduled reminders

    /// Re-creates every scheduled reminder from the current settings.
    func reschedule() {
        let defaults = UserDefaults.standard
        center.removePendingNotificationRequests(withIdentifiers: [ID.evening, ID.weekly, ID.monthly])
        guard defaults.bool(forKey: SettingsKey.notificationsEnabled) else { return }

        if defaults.bool(forKey: SettingsKey.eveningReminder) {
            let minutes = defaults.object(forKey: SettingsKey.eveningReminderMinutes) as? Int ?? 21 * 60
            var components = DateComponents()
            components.hour = minutes / 60
            components.minute = minutes % 60
            schedule(
                id: ID.evening,
                title: "Bugünü kaydettin mi?",
                body: "Gün içindeki harcamalarını eklemek 10 saniye sürer.",
                components: components
            )
        }

        if defaults.bool(forKey: SettingsKey.weeklySummary) {
            var components = DateComponents()
            components.weekday = 1 // Sunday
            components.hour = 19
            components.minute = 30
            schedule(
                id: ID.weekly,
                title: "Haftalık özetin hazır",
                body: "Bu hafta paranın nereye gittiğine bir göz at.",
                components: components
            )
        }

        if defaults.bool(forKey: SettingsKey.monthlyReport) {
            var components = DateComponents()
            components.day = 1
            components.hour = 10
            components.minute = 0
            schedule(
                id: ID.monthly,
                title: "Ay sonu raporu",
                body: "Geçen ayın gelir, gider ve kategori dağılımı seni bekliyor.",
                components: components
            )
        }
    }

    private func schedule(id: String, title: String, body: String, components: DateComponents) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private func sendNow(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    // MARK: Budget alerts (80% and 100%)

    func checkBudgets(after record: Record, context: ModelContext) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: SettingsKey.notificationsEnabled), record.isExpense else { return }

        let start = record.date.startOfMonth
        let end = record.date.endOfMonth
        let descriptor = FetchDescriptor<Record>(predicate: #Predicate<Record> { item in
            item.date >= start && item.date < end
        })
        let monthExpenses = ((try? context.fetch(descriptor)) ?? []).expenses

        if let category = record.category, category.monthlyBudget > 0 {
            let spent = monthExpenses.filter { $0.category?.uid == category.uid }.total
            alertIfCrossed(name: "\(category.name) bütçen", spent: spent, before: spent - record.amount, budget: category.monthlyBudget)
        }

        let overall = defaults.double(forKey: SettingsKey.monthlyBudget)
        if overall > 0 {
            let spent = monthExpenses.total
            alertIfCrossed(name: "Aylık bütçen", spent: spent, before: spent - record.amount, budget: overall)
        }
    }

    private func alertIfCrossed(name: String, spent: Double, before: Double, budget: Double) {
        let ratioBefore = before / budget
        let ratioAfter = spent / budget
        if ratioBefore < 1, ratioAfter >= 1 {
            sendNow(title: "\(name) aşıldı", body: "\(Money.format(budget)) sınırını \(Money.format(spent - budget)) geçtin.")
        } else if ratioBefore < 0.8, ratioAfter >= 0.8 {
            sendNow(title: "\(name) %80'e ulaştı", body: "Bu ay \(Money.format(budget - spent)) hakkın kaldı.")
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
