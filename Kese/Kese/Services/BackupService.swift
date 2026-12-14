import Foundation
import SwiftData

/// JSON backup / restore and CSV export.
enum BackupService {
    // MARK: File format

    struct BackupFile: Codable {
        var version: Int = 1
        var createdAt: Date
        var categories: [CategoryDTO]
        var records: [RecordDTO]
        var recurring: [RecurringDTO]
        var assets: [AssetDTO]
        var challenges: [ChallengeDTO]
    }

    struct CategoryDTO: Codable {
        var uid: UUID, name: String, icon: String, colorHex: String, order: Int, keywords: String, monthlyBudget: Double
    }

    struct RecordDTO: Codable {
        var uid: UUID, amount: Double, kind: String, date: Date, note: String, categoryID: UUID?
        var paymentMethod: String?, installmentGroup: UUID?, installmentIndex: Int, installmentTotal: Int
        var recurringID: UUID?, createdAt: Date
    }

    struct RecurringDTO: Codable {
        var uid: UUID, title: String, amount: Double, kind: String, categoryID: UUID?, dayOfMonth: Int
        var isActive: Bool, startDate: Date, lastPostedPeriod: String
    }

    struct AssetDTO: Codable {
        var uid: UUID, name: String, type: String, quantity: Double, averageCost: Double, currentPrice: Double
        var priceSourceID: String, note: String, updatedAt: Date, createdAt: Date
    }

    struct ChallengeDTO: Codable {
        var uid: UUID, title: String, categoryID: UUID?, limitAmount: Double, durationDays: Int, startDate: Date
    }

    enum BackupError: LocalizedError {
        case unreadable
        var errorDescription: String? { "Bu dosya bir Kese yedeği gibi görünmüyor." }
    }

    // MARK: Export

    static func makeBackup(context: ModelContext) throws -> URL {
        let categories = try context.fetch(FetchDescriptor<EntryCategory>(sortBy: [SortDescriptor(\.order)]))
        let records = try context.fetch(FetchDescriptor<Record>(sortBy: [SortDescriptor(\.date)]))
        let recurring = try context.fetch(FetchDescriptor<RecurringItem>())
        let assets = try context.fetch(FetchDescriptor<Asset>())
        let challenges = try context.fetch(FetchDescriptor<Challenge>())

        let file = BackupFile(
            createdAt: .now,
            categories: categories.map {
                CategoryDTO(uid: $0.uid, name: $0.name, icon: $0.icon, colorHex: $0.colorHex, order: $0.order, keywords: $0.keywords, monthlyBudget: $0.monthlyBudget)
            },
            records: records.map {
                RecordDTO(uid: $0.uid, amount: $0.amount, kind: $0.kindRaw, date: $0.date, note: $0.note, categoryID: $0.category?.uid,
                          paymentMethod: $0.paymentMethodRaw, installmentGroup: $0.installmentGroup, installmentIndex: $0.installmentIndex,
                          installmentTotal: $0.installmentTotal, recurringID: $0.recurringID, createdAt: $0.createdAt)
            },
            recurring: recurring.map {
                RecurringDTO(uid: $0.uid, title: $0.title, amount: $0.amount, kind: $0.kindRaw, categoryID: $0.categoryID, dayOfMonth: $0.dayOfMonth,
                             isActive: $0.isActive, startDate: $0.startDate, lastPostedPeriod: $0.lastPostedPeriod)
            },
            assets: assets.map {
                AssetDTO(uid: $0.uid, name: $0.name, type: $0.typeRaw, quantity: $0.quantity, averageCost: $0.averageCost, currentPrice: $0.currentPrice,
                         priceSourceID: $0.priceSourceID, note: $0.note, updatedAt: $0.updatedAt, createdAt: $0.createdAt)
            },
            challenges: challenges.map {
                ChallengeDTO(uid: $0.uid, title: $0.title, categoryID: $0.categoryID, limitAmount: $0.limitAmount, durationDays: $0.durationDays, startDate: $0.startDate)
            }
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(file)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Kese-Yedek-\(fileDate()).json")
        try data.write(to: url, options: .atomic)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: SettingsKey.lastBackup)
        return url
    }

    static func makeCSV(context: ModelContext) throws -> URL {
        let records = try context.fetch(FetchDescriptor<Record>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
        let dateFormatter = DateFormatter()
        dateFormatter.locale = TextNormalizer.turkish
        dateFormatter.dateFormat = "dd.MM.yyyy HH:mm"
        let numberFormatter = NumberFormatter()
        numberFormatter.locale = TextNormalizer.turkish
        numberFormatter.numberStyle = .decimal
        numberFormatter.usesGroupingSeparator = false
        numberFormatter.minimumFractionDigits = 2
        numberFormatter.maximumFractionDigits = 2

        func escape(_ value: String) -> String {
            let needsQuotes = value.contains(";") || value.contains("\"") || value.contains("\n")
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return needsQuotes ? "\"\(escaped)\"" : escaped
        }

        // Semicolon separated + BOM: opens correctly in Turkish Excel.
        var lines = ["Tarih;Tür;Kategori;Tutar;Para birimi;Not;Ödeme yöntemi;Taksit"]
        for record in records {
            let installment = record.isInstallment ? "\(record.installmentIndex)/\(record.installmentTotal)" : ""
            let columns = [
                dateFormatter.string(from: record.date),
                record.kind.title,
                record.isExpense ? (record.category?.name ?? "Kategorisiz") : "",
                numberFormatter.string(from: NSNumber(value: record.amount)) ?? "\(record.amount)",
                Money.currencyCode,
                record.note,
                record.paymentMethod?.title ?? "",
                installment
            ]
            lines.append(columns.map(escape).joined(separator: ";"))
        }

        let text = "\u{FEFF}" + lines.joined(separator: "\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Kese-Kayitlar-\(fileDate()).csv")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: Restore

    /// Replaces all data with the backup's contents. Returns the number of records restored.
    @discardableResult
    static func restore(from url: URL, context: ModelContext) throws -> Int {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let file = try? decoder.decode(BackupFile.self, from: data) else { throw BackupError.unreadable }

        Persistence.deleteEverything(context)

        var categoriesByID: [UUID: EntryCategory] = [:]
        for dto in file.categories {
            let category = EntryCategory(name: dto.name, icon: dto.icon, colorHex: dto.colorHex, order: dto.order, keywords: dto.keywords, monthlyBudget: dto.monthlyBudget)
            category.uid = dto.uid
            context.insert(category)
            categoriesByID[dto.uid] = category
        }

        for dto in file.records {
            let record = Record(amount: dto.amount, kind: EntryKind(rawValue: dto.kind) ?? .expense, date: dto.date, note: dto.note,
                                category: dto.categoryID.flatMap { categoriesByID[$0] })
            record.uid = dto.uid
            record.paymentMethodRaw = dto.paymentMethod
            record.installmentGroup = dto.installmentGroup
            record.installmentIndex = dto.installmentIndex
            record.installmentTotal = dto.installmentTotal
            record.recurringID = dto.recurringID
            record.createdAt = dto.createdAt
            context.insert(record)
        }

        for dto in file.recurring {
            let item = RecurringItem(title: dto.title, amount: dto.amount, kind: EntryKind(rawValue: dto.kind) ?? .expense,
                                     categoryID: dto.categoryID, dayOfMonth: dto.dayOfMonth, startDate: dto.startDate)
            item.uid = dto.uid
            item.isActive = dto.isActive
            item.lastPostedPeriod = dto.lastPostedPeriod
            context.insert(item)
        }

        for dto in file.assets {
            let asset = Asset(name: dto.name, type: AssetType(rawValue: dto.type) ?? .other, quantity: dto.quantity, averageCost: dto.averageCost,
                              currentPrice: dto.currentPrice, priceSourceID: dto.priceSourceID, note: dto.note)
            asset.uid = dto.uid
            asset.updatedAt = dto.updatedAt
            asset.createdAt = dto.createdAt
            context.insert(asset)
        }

        for dto in file.challenges {
            let challenge = Challenge(title: dto.title, categoryID: dto.categoryID, limitAmount: dto.limitAmount, durationDays: dto.durationDays, startDate: dto.startDate)
            challenge.uid = dto.uid
            context.insert(challenge)
        }

        try context.save()
        return file.records.count
    }

    private static func fileDate() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: .now)
    }
}
