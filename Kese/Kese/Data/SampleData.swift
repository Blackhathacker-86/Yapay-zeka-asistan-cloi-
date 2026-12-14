import Foundation
import SwiftData

/// Realistic demo data — used by previews and by the "Örnek veri ekle" button (Debug builds only).
enum SampleData {
    static func insert(into context: ModelContext, now: Date = .now) {
        let categories = (try? context.fetch(FetchDescriptor<EntryCategory>(sortBy: [SortDescriptor(\.order)]))) ?? []
        guard !categories.isEmpty else { return }

        func category(_ name: String) -> EntryCategory? {
            categories.first { $0.name == name }
        }

        let templates: [(category: String, range: ClosedRange<Double>, notes: [String])] = [
            ("Market", 80...950, ["Migros", "A101", "BİM", "Haftalık alışveriş", ""]),
            ("Yemek", 90...650, ["Öğle yemeği", "Kahve", "Yemeksepeti", "Akşam yemeği", ""]),
            ("Ulaşım", 25...1200, ["İstanbulkart", "Taksi", "Benzin", ""]),
            ("Eğlence", 120...800, ["Sinema", "Konser", "Steam", ""]),
            ("Giyim", 300...2500, ["Zara", "Ayakkabı", ""]),
            ("Sağlık", 60...900, ["Eczane", "Diş", ""])
        ]

        let calendar = Calendar.current
        for dayOffset in 0..<80 {
            let day = now.startOfDay.adding(days: -dayOffset)
            for _ in 0..<Int.random(in: 0...2) {
                guard let template = templates.randomElement() else { continue }
                let amount = (Double.random(in: template.range) / 5).rounded() * 5
                let minutes = Int.random(in: 480...1320)
                guard let date = calendar.date(byAdding: .minute, value: minutes, to: day), date <= now else { continue }
                context.insert(Record(
                    amount: amount,
                    kind: .expense,
                    date: date,
                    note: template.notes.randomElement() ?? "",
                    category: category(template.category)
                ))
            }
        }

        for monthOffset in 0..<3 {
            let monthStart = now.startOfMonth.adding(months: -monthOffset)
            let salaryDate = monthStart.adding(days: 0).addingTimeInterval(10 * 3600)
            if salaryDate <= now {
                context.insert(Record(amount: 52_000, kind: .income, date: salaryDate, note: "Maaş"))
            }
            let rentDate = monthStart.adding(days: 4).addingTimeInterval(11 * 3600)
            if rentDate <= now {
                context.insert(Record(amount: 17_500, kind: .expense, date: rentDate, note: "Ev kirası", category: category("Kira")))
            }
            let billDate = monthStart.adding(days: 12).addingTimeInterval(14 * 3600)
            if billDate <= now {
                context.insert(Record(amount: Double.random(in: 900...1600).rounded(), kind: .expense, date: billDate, note: "Elektrik", category: category("Fatura")))
            }
        }
    }
}
