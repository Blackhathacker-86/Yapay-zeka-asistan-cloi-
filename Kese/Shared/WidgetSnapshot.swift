import Foundation

/// The App Group shared by the app and the widget extension.
/// Its id comes from the `KeseAppGroup` Info.plist key (= the APP_GROUP_ID build setting).
enum AppGroup {
    static let id: String = {
        if let value = Bundle.main.object(forInfoDictionaryKey: "KeseAppGroup") as? String,
           !value.isEmpty, !value.contains("$(") {
            return value
        }
        return "group.com.example.kese"
    }()

    /// False when the App Groups capability is missing from the signed app (e.g. not set up in Xcode).
    static var isAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: id) ?? .standard
    }
}

/// Links the widgets use to open the app: kese://add, kese://add?category=Market, kese://add?kind=income, kese://summary
enum DeepLink {
    static let scheme = "kese"

    static func add(category: String? = nil, income: Bool = false) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "add"
        var items: [URLQueryItem] = []
        if let category { items.append(URLQueryItem(name: "category", value: category)) }
        if income { items.append(URLQueryItem(name: "kind", value: "income")) }
        components.queryItems = items.isEmpty ? nil : items
        return components.url ?? URL(string: "kese://add")!
    }

    static let summary = URL(string: "kese://summary")!
    static let history = URL(string: "kese://history")!
}

/// A small summary the app writes after every change and the widget reads.
/// Keeping it tiny means the widget never has to open the database.
struct WidgetSnapshot: Codable, Equatable {
    struct CategoryItem: Codable, Hashable, Identifiable {
        var name: String
        var icon: String
        var colorHex: String
        var total: Double
        var id: String { name }
    }

    struct RecentItem: Codable, Hashable, Identifiable {
        var title: String
        var amount: Double
        var isExpense: Bool
        var date: Date
        var icon: String
        var colorHex: String
        var id: String { "\(title)-\(date.timeIntervalSince1970)-\(amount)" }
    }

    var generatedAt: Date
    var monthStart: Date
    var currencyCode: String
    var accentHex: String
    var monthExpense: Double
    var monthIncome: Double
    var monthlyBudget: Double
    /// "yyyy-MM-dd" → expenses of that day, for the snapshot's month.
    var dailyExpense: [String: Double]
    var topCategories: [CategoryItem]
    var quickCategories: [CategoryItem]
    var recent: [RecentItem]

    private static let storageKey = "widget.snapshot.v1"

    static func load() -> WidgetSnapshot? {
        guard let data = AppGroup.defaults.data(forKey: storageKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(self) else { return }
        AppGroup.defaults.set(data, forKey: Self.storageKey)
    }

    static func dayKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: Values as of a given moment (the widget timeline moves past midnight and month ends)

    func isCurrent(at date: Date) -> Bool {
        monthStart.isSameMonth(as: date)
    }

    func spent(at date: Date) -> Double {
        isCurrent(at: date) ? monthExpense : 0
    }

    func income(at date: Date) -> Double {
        isCurrent(at: date) ? monthIncome : 0
    }

    func today(at date: Date) -> Double {
        isCurrent(at: date) ? (dailyExpense[Self.dayKey(date)] ?? 0) : 0
    }

    func budgetLeft(at date: Date) -> Double? {
        monthlyBudget > 0 ? monthlyBudget - spent(at: date) : nil
    }

    func budgetRatio(at date: Date) -> Double? {
        monthlyBudget > 0 ? spent(at: date) / monthlyBudget : nil
    }

    /// What can still be spent per day for the rest of the month.
    func dailyAllowance(at date: Date) -> Double? {
        guard let left = budgetLeft(at: date) else { return nil }
        let calendar = Calendar.current
        let day = calendar.component(.day, from: date)
        let length = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        return max(left, 0) / Double(max(length - day + 1, 1))
    }

    func categories(at date: Date) -> [CategoryItem] {
        isCurrent(at: date) ? topCategories : []
    }

    // MARK: Samples

    static let defaultQuickCategories: [CategoryItem] = [
        CategoryItem(name: "Market", icon: "cart.fill", colorHex: "#34C77B", total: 0),
        CategoryItem(name: "Yemek", icon: "fork.knife", colorHex: "#4A90E2", total: 0),
        CategoryItem(name: "Ulaşım", icon: "bus.fill", colorHex: "#F5A623", total: 0),
        CategoryItem(name: "Fatura", icon: "doc.text.fill", colorHex: "#F0607A", total: 0)
    ]

    /// Shown in the widget gallery and while the widget loads.
    static var placeholder: WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            generatedAt: now,
            monthStart: now.startOfMonth,
            currencyCode: "TRY",
            accentHex: "#5FD39B",
            monthExpense: 18_450,
            monthIncome: 52_000,
            monthlyBudget: 30_000,
            dailyExpense: [dayKey(now): 385],
            topCategories: [
                CategoryItem(name: "Market", icon: "cart.fill", colorHex: "#34C77B", total: 6_240),
                CategoryItem(name: "Yemek", icon: "fork.knife", colorHex: "#4A90E2", total: 4_180),
                CategoryItem(name: "Ulaşım", icon: "bus.fill", colorHex: "#F5A623", total: 2_310)
            ],
            quickCategories: defaultQuickCategories,
            recent: []
        )
    }
}
