import Foundation
import SwiftData

enum Persistence {
    static let schema = Schema([
        Record.self,
        EntryCategory.self,
        RecurringItem.self,
        Asset.self,
        Challenge.self
    ])

    /// One container shared by the app and its App Intents (Siri, Shortcuts, Back Tap).
    static let container: ModelContainer = {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Veritabanı açılamadı: \(error)")
        }
    }()

    /// In-memory container with sample data, for SwiftUI previews.
    static let preview: ModelContainer = {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        insertDefaultCategories(into: context)
        SampleData.insert(into: context)
        try? context.save()
        return container
    }()

    static func seedIfNeeded(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: SettingsKey.didSeed) else { return }
        let count = (try? context.fetchCount(FetchDescriptor<EntryCategory>())) ?? 0
        if count == 0 {
            insertDefaultCategories(into: context)
            try? context.save()
        }
        defaults.set(true, forKey: SettingsKey.didSeed)
    }

    static func insertDefaultCategories(into context: ModelContext) {
        for (index, item) in DefaultCategories.all.enumerated() {
            context.insert(EntryCategory(
                name: item.name,
                icon: item.icon,
                colorHex: item.color,
                order: index,
                keywords: item.keywords
            ))
        }
    }

    /// Deletes every object. Used by "Tüm verileri sil" and by backup restore.
    static func deleteEverything(_ context: ModelContext) {
        func wipe<T: PersistentModel>(_ type: T.Type) {
            let all = (try? context.fetch(FetchDescriptor<T>())) ?? []
            for object in all { context.delete(object) }
        }
        wipe(Record.self)
        wipe(RecurringItem.self)
        wipe(Asset.self)
        wipe(Challenge.self)
        wipe(EntryCategory.self)
        try? context.save()
    }
}

enum DefaultCategories {
    struct Item {
        let name: String
        let icon: String
        let color: String
        let keywords: String
    }

    static let otherName = "Diğer"

    static let all: [Item] = [
        Item(name: "Market", icon: "cart.fill", color: "#34C77B",
             keywords: "market,migros,a101,bim,şok,carrefour,carrefoursa,file,macro,manav,kasap,fırın,ekmek,süt,bakkal"),
        Item(name: "Yemek", icon: "fork.knife", color: "#4A90E2",
             keywords: "yemek,restoran,lokanta,kafe,cafe,kahve,starbucks,getir,yemeksepeti,burger,pizza,döner,kebap,öğle,tatlı"),
        Item(name: "Ulaşım", icon: "bus.fill", color: "#F5A623",
             keywords: "ulaşım,taksi,otobüs,metro,metrobüs,marmaray,vapur,benzin,akaryakıt,mazot,otopark,uber,bitaksi,istanbulkart,köprü,otoyol,uçak,bilet"),
        Item(name: "Fatura", icon: "doc.text.fill", color: "#F0607A",
             keywords: "fatura,elektrik,su,doğalgaz,internet,telefon,turkcell,vodafone,türk telekom,aidat"),
        Item(name: "Kira", icon: "house.fill", color: "#9D84F7",
             keywords: "kira,ev kirası"),
        Item(name: "Sağlık", icon: "cross.case.fill", color: "#2EC4B6",
             keywords: "sağlık,eczane,ilaç,hastane,doktor,diş,muayene,vitamin,spor,gym"),
        Item(name: "Giyim", icon: "tshirt.fill", color: "#FF7A66",
             keywords: "giyim,kıyafet,ayakkabı,zara,lcw,mavi,koton,defacto,trendyol,pantolon,mont"),
        Item(name: "Eğlence", icon: "film.fill", color: "#F5C542",
             keywords: "eğlence,sinema,netflix,spotify,youtube,disney,konser,tiyatro,oyun,steam,playstation,bar"),
        Item(name: otherName, icon: "shippingbox.fill", color: "#8E8E93",
             keywords: "")
    ]
}
