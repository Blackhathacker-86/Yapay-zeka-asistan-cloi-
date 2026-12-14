import Foundation

// MARK: - Settings keys (UserDefaults / @AppStorage)

enum SettingsKey {
    static let appearance = "appearance"            // "system" | "light" | "dark"
    static let currency = "currency"                // ISO code, default TRY
    static let accentHex = "accentHex"
    static let monthlyBudget = "monthlyBudget"
    static let faceIDEnabled = "faceIDEnabled"
    static let notificationsEnabled = "notificationsEnabled"
    static let eveningReminder = "eveningReminder"
    static let eveningReminderMinutes = "eveningReminderMinutes"
    static let weeklySummary = "weeklySummary"
    static let monthlyReport = "monthlyReport"
    static let quickSetupDismissed = "quickSetupDismissed"
    static let quickSetupDone = "quickSetupDone"
    static let lastBackup = "lastBackup"
    static let didSeed = "didSeed.v1"
    static let debugUnlock = "debugUnlock"
}

// MARK: - Text

enum TextNormalizer {
    static let turkish = Locale(identifier: "tr_TR")

    /// Lowercases with Turkish rules (İ → i, I → ı) and trims punctuation.
    static func normalize(_ text: String) -> String {
        text.lowercased(with: turkish)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
    }

    static func upper(_ text: String) -> String {
        text.uppercased(with: turkish)
    }
}

extension String {
    /// "migros haftalık" → "Migros haftalık"
    var capitalizedFirst: String {
        guard let first = first else { return self }
        return String(first).uppercased(with: TextNormalizer.turkish) + dropFirst()
    }
}

// MARK: - Money

enum Money {
    static let locale = Locale(identifier: "tr_TR")

    static var currencyCode: String {
        UserDefaults.standard.string(forKey: SettingsKey.currency) ?? "TRY"
    }

    static let supportedCurrencies: [(code: String, name: String)] = [
        ("TRY", "Türk lirası"),
        ("USD", "ABD doları"),
        ("EUR", "Euro"),
        ("GBP", "İngiliz sterlini"),
        ("CHF", "İsviçre frangı"),
        ("JPY", "Japon yeni"),
        ("CAD", "Kanada doları"),
        ("AUD", "Avustralya doları"),
        ("AZN", "Azerbaycan manatı"),
        ("SAR", "Suudi riyali"),
        ("AED", "BAE dirhemi"),
        ("RUB", "Rus rublesi")
    ]

    /// ₺1.250 or ₺1.250,50 — decimals only when needed.
    static func format(_ value: Double, code: String? = nil) -> String {
        let code = code ?? currencyCode
        let hasFraction = abs(value - value.rounded()) > 0.004
        return value.formatted(
            .currency(code: code)
                .locale(locale)
                .precision(.fractionLength(hasFraction ? 2 : 0))
        )
    }

    /// Always with two decimals — used for prices on the paywall and portfolio.
    static func precise(_ value: Double, code: String? = nil) -> String {
        value.formatted(
            .currency(code: code ?? currencyCode)
                .locale(locale)
                .precision(.fractionLength(2))
        )
    }

    static func signed(_ value: Double) -> String {
        (value >= 0 ? "+" : "−") + format(abs(value))
    }

    static func percent(_ ratio: Double) -> String {
        let value = Int((ratio * 100).rounded())
        return "%\(value)"
    }

    static var symbol: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currencyCode
        return formatter.currencySymbol ?? currencyCode
    }

    /// Text field value for an amount: 1250.5 → "1250,5"
    static func inputString(_ value: Double) -> String {
        guard value > 0 else { return "" }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 8
        return formatter.string(from: NSNumber(value: value)) ?? ""
    }
}

// MARK: - Dates

extension Date {
    var startOfMonth: Date {
        Calendar.current.dateInterval(of: .month, for: self)?.start ?? self
    }

    var endOfMonth: Date {
        Calendar.current.date(byAdding: .month, value: 1, to: startOfMonth) ?? self
    }

    var startOfDay: Date { Calendar.current.startOfDay(for: self) }

    func adding(months: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: months, to: self) ?? self
    }

    func adding(days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }

    /// "2026-12"
    var periodKey: String {
        let parts = Calendar.current.dateComponents([.year, .month], from: self)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    static func fromPeriodKey(_ key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]) else { return nil }
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: 1))
    }

    func isSameMonth(as other: Date) -> Bool {
        Calendar.current.isDate(self, equalTo: other, toGranularity: .month)
    }
}

enum DateText {
    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = TextNormalizer.turkish
        formatter.dateFormat = format
        return formatter
    }

    private static let monthYearFormatter = makeFormatter("LLLL yyyy")
    private static let dayFormatter = makeFormatter("d MMMM EEEE")
    private static let fullFormatter = makeFormatter("d MMMM yyyy · HH:mm")
    private static let shortFormatter = makeFormatter("d MMM")
    private static let shortYearFormatter = makeFormatter("d MMM yyyy")
    private static let monthShortFormatter = makeFormatter("LLL")
    private static let timeFormatter = makeFormatter("HH:mm")

    static func monthYear(_ date: Date) -> String { monthYearFormatter.string(from: date) }
    static func full(_ date: Date) -> String { fullFormatter.string(from: date) }
    static func short(_ date: Date) -> String { shortFormatter.string(from: date) }
    static func shortWithYear(_ date: Date) -> String { shortYearFormatter.string(from: date) }
    static func monthShort(_ date: Date) -> String { monthShortFormatter.string(from: date) }
    static func time(_ date: Date) -> String { timeFormatter.string(from: date) }

    /// "Bugün", "Dün" or "12 Aralık Cuma"
    static func day(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Bugün" }
        if calendar.isDateInYesterday(date) { return "Dün" }
        return dayFormatter.string(from: date)
    }
}
