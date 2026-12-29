import AppIntents
import Foundation
import SwiftData

/// "Hey Siri, Kese ile harcama ekle" → Siri asks "Ne kadar, nereye?" → "250 market" → saved.
/// The same intent can be bound to Back Tap, the Action Button or a Home Screen shortcut.
struct QuickAddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Hızlı harcama ekle"
    static var description = IntentDescription("“250 market” gibi yazarak ya da söyleyerek harcama ekler. Başına + koyarsan gelir olarak kaydedilir.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Harcama", requestValueDialog: IntentDialog("Ne kadar, nereye harcadın?"))
    var text: String

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$text) ekle")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = Persistence.container.mainContext
        Persistence.seedIfNeeded(context)
        let categories = (try? context.fetch(FetchDescriptor<EntryCategory>(sortBy: [SortDescriptor(\.order)]))) ?? []
        let parsed = QuickParser.parse(text, categories: categories)

        guard let amount = parsed.amount, amount > 0 else {
            return .result(dialog: IntentDialog(stringLiteral: "Tutarı anlayamadım. “250 market” gibi söyleyebilirsin."))
        }

        let category: EntryCategory? = parsed.kind == .expense
            ? (parsed.category ?? categories.first(where: { $0.name == DefaultCategories.otherName }) ?? categories.last)
            : nil

        let record = Record(amount: amount, kind: parsed.kind, date: parsed.date ?? .now, note: parsed.note, category: category)
        context.insert(record)
        try? context.save()
        NotificationService.shared.checkBudgets(after: record, context: context)
        WidgetSync.refresh(context: context)

        let label = parsed.kind == .income ? "gelir" : (category?.name ?? "harcama")
        return .result(dialog: IntentDialog(stringLiteral: "\(Money.format(amount)) \(label) eklendi."))
    }
}

/// Opens the app straight on the "add" sheet.
struct OpenAddEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "Harcama ekleme ekranını aç"
    static var description = IntentDescription("Kese'yi doğrudan harcama ekleme ekranıyla açar.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.openAdd(kind: .expense)
        return .result()
    }
}

/// Opens the app on the "add income" sheet.
struct OpenAddIncomeIntent: AppIntent {
    static var title: LocalizedStringResource = "Gelir ekleme ekranını aç"
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.openAdd(kind: .income)
        return .result()
    }
}

struct KeseShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickAddExpenseIntent(),
            phrases: [
                "\(.applicationName) ile harcama ekle",
                "\(.applicationName) harcama ekle",
                "\(.applicationName) ile harcama yaz"
            ],
            shortTitle: "Hızlı harcama",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: OpenAddEntryIntent(),
            phrases: [
                "\(.applicationName) aç",
                "\(.applicationName) harcama ekranı"
            ],
            shortTitle: "Harcama ekranı",
            systemImageName: "square.and.pencil"
        )
        AppShortcut(
            intent: OpenAddIncomeIntent(),
            phrases: [
                "\(.applicationName) ile gelir ekle"
            ],
            shortTitle: "Gelir ekle",
            systemImageName: "arrow.down.circle.fill"
        )
    }
}
