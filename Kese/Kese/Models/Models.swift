import Foundation
import SwiftData

// MARK: - Enums

enum EntryKind: String, Codable, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }
    var title: String { self == .expense ? "Gider" : "Gelir" }
}

enum PaymentMethod: String, Codable, CaseIterable, Identifiable {
    case cash
    case creditCard
    case debitCard
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cash: return "Nakit"
        case .creditCard: return "Kredi kartı"
        case .debitCard: return "Banka kartı"
        case .transfer: return "Havale / EFT"
        }
    }

    var icon: String {
        switch self {
        case .cash: return "banknote"
        case .creditCard: return "creditcard.fill"
        case .debitCard: return "creditcard"
        case .transfer: return "arrow.left.arrow.right"
        }
    }
}

enum AssetType: String, Codable, CaseIterable, Identifiable {
    case crypto
    case currency
    case gold
    case fund
    case stock
    case deposit
    case realEstate
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .crypto: return "Kripto"
        case .currency: return "Döviz"
        case .gold: return "Altın"
        case .fund: return "Fon"
        case .stock: return "Hisse"
        case .deposit: return "Mevduat"
        case .realEstate: return "Gayrimenkul"
        case .other: return "Diğer"
        }
    }

    var icon: String {
        switch self {
        case .crypto: return "bitcoinsign.circle.fill"
        case .currency: return "dollarsign.circle.fill"
        case .gold: return "seal.fill"
        case .fund: return "chart.pie.fill"
        case .stock: return "chart.line.uptrend.xyaxis"
        case .deposit: return "building.columns.fill"
        case .realEstate: return "house.fill"
        case .other: return "square.stack.3d.up.fill"
        }
    }

    var colorHex: String {
        switch self {
        case .crypto: return "#F7931A"
        case .currency: return "#4BA3F5"
        case .gold: return "#E9C46A"
        case .fund: return "#9D84F7"
        case .stock: return "#5FD39B"
        case .deposit: return "#2EC4B6"
        case .realEstate: return "#FF7A66"
        case .other: return "#8E8E93"
        }
    }

    /// Hint shown under the "price source" field when adding an asset.
    var sourceHint: String? {
        switch self {
        case .crypto: return "CoinGecko kimliği, ör. bitcoin, ethereum, solana"
        case .currency: return "Döviz kodu, ör. USD, EUR, GBP"
        case .gold: return "GRAM yazarsan gram altın fiyatı otomatik çekilmeye çalışılır"
        default: return nil
        }
    }
}

// MARK: - Category

@Model
final class EntryCategory {
    var uid: UUID = UUID()
    var name: String = ""
    var icon: String = "shippingbox.fill"
    var colorHex: String = "#8E8E93"
    var order: Int = 0
    /// Comma separated words used by the quick-type parser ("migros, a101, bim").
    var keywords: String = ""
    /// Monthly limit for this category. 0 means no budget.
    var monthlyBudget: Double = 0

    @Relationship(deleteRule: .nullify, inverse: \Record.category)
    var records: [Record]? = []

    init(name: String, icon: String, colorHex: String, order: Int, keywords: String = "", monthlyBudget: Double = 0) {
        self.uid = UUID()
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.order = order
        self.keywords = keywords
        self.monthlyBudget = monthlyBudget
    }

    var keywordList: [String] {
        keywords
            .split(separator: ",")
            .map { TextNormalizer.normalize(String($0)) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Record (an expense or an income)

@Model
final class Record {
    var uid: UUID = UUID()
    var amount: Double = 0
    var kindRaw: String = EntryKind.expense.rawValue
    var date: Date = Date()
    var note: String = ""
    var category: EntryCategory?
    var paymentMethodRaw: String?
    /// Records created together as installments share this id.
    var installmentGroup: UUID?
    var installmentIndex: Int = 0
    var installmentTotal: Int = 0
    /// Set when the record was posted automatically by a recurring payment.
    var recurringID: UUID?
    var createdAt: Date = Date()

    init(amount: Double, kind: EntryKind, date: Date, note: String = "", category: EntryCategory? = nil) {
        self.uid = UUID()
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.date = date
        self.note = note
        self.category = category
        self.createdAt = Date()
    }

    var kind: EntryKind {
        get { EntryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var paymentMethod: PaymentMethod? {
        get { paymentMethodRaw.flatMap(PaymentMethod.init(rawValue:)) }
        set { paymentMethodRaw = newValue?.rawValue }
    }

    var isExpense: Bool { kind == .expense }
    var isInstallment: Bool { installmentGroup != nil && installmentTotal > 1 }

    var title: String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if isExpense { return category?.name ?? "Harcama" }
        return "Gelir"
    }
}

// MARK: - Recurring payment / income

@Model
final class RecurringItem {
    var uid: UUID = UUID()
    var title: String = ""
    var amount: Double = 0
    var kindRaw: String = EntryKind.expense.rawValue
    var categoryID: UUID?
    /// 1...31 — clamped to the month's length when posting.
    var dayOfMonth: Int = 1
    var isActive: Bool = true
    var startDate: Date = Date()
    /// "yyyy-MM" of the last month that was posted.
    var lastPostedPeriod: String = ""

    init(title: String, amount: Double, kind: EntryKind, categoryID: UUID?, dayOfMonth: Int, startDate: Date = .now) {
        self.uid = UUID()
        self.title = title
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.categoryID = categoryID
        self.dayOfMonth = dayOfMonth
        self.startDate = startDate
        self.isActive = true
        self.lastPostedPeriod = ""
    }

    var kind: EntryKind {
        get { EntryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }
}

// MARK: - Portfolio asset

@Model
final class Asset {
    var uid: UUID = UUID()
    var name: String = ""
    var typeRaw: String = AssetType.other.rawValue
    var quantity: Double = 0
    /// Average unit cost, in the app currency.
    var averageCost: Double = 0
    /// Current unit price, in the app currency.
    var currentPrice: Double = 0
    /// CoinGecko id for crypto, ISO code for currencies, "GRAM" for gram gold.
    var priceSourceID: String = ""
    var note: String = ""
    var updatedAt: Date = Date()
    var createdAt: Date = Date()

    init(name: String, type: AssetType, quantity: Double, averageCost: Double, currentPrice: Double, priceSourceID: String = "", note: String = "") {
        self.uid = UUID()
        self.name = name
        self.typeRaw = type.rawValue
        self.quantity = quantity
        self.averageCost = averageCost
        self.currentPrice = currentPrice
        self.priceSourceID = priceSourceID
        self.note = note
        self.updatedAt = Date()
        self.createdAt = Date()
    }

    var type: AssetType {
        get { AssetType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    var totalValue: Double { quantity * currentPrice }
    var totalCost: Double { quantity * averageCost }
    var profit: Double { totalValue - totalCost }
    var profitRatio: Double { totalCost > 0 ? profit / totalCost : 0 }
}

// MARK: - Savings challenge

@Model
final class Challenge {
    var uid: UUID = UUID()
    var title: String = ""
    /// nil means "all expenses".
    var categoryID: UUID?
    /// Spending allowed during the challenge. 0 means "no spending at all".
    var limitAmount: Double = 0
    var durationDays: Int = 7
    var startDate: Date = Date()

    init(title: String, categoryID: UUID?, limitAmount: Double, durationDays: Int, startDate: Date = .now) {
        self.uid = UUID()
        self.title = title
        self.categoryID = categoryID
        self.limitAmount = limitAmount
        self.durationDays = durationDays
        self.startDate = startDate
    }

    var start: Date { Calendar.current.startOfDay(for: startDate) }

    var endDate: Date {
        Calendar.current.date(byAdding: .day, value: durationDays, to: start) ?? start
    }
}
