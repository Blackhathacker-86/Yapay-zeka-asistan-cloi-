import SwiftData
import SwiftUI

struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]
    @State private var editing: CategoryEditRequest?

    var body: some View {
        List {
            Section {
                ForEach(categories) { category in
                    Button { editing = CategoryEditRequest(category: category) } label: {
                        HStack(spacing: 12) {
                            CategoryIcon(icon: category.icon, color: category.color, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(category.name)
                                if !category.keywords.isEmpty {
                                    Text(category.keywords)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            if category.monthlyBudget > 0 {
                                Text(Money.format(category.monthlyBudget))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
            } footer: {
                Text("Sıralamayı değiştirmek için Düzenle'ye dokun. Anahtar kelimeler “Hızlı yaz” ve Siri'nin kategoriyi tanımasını sağlar (ör. migros → Market). Silinen kategorideki kayıtlar “Kategorisiz” olur.")
            }
        }
        .navigationTitle("Kategoriler")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = CategoryEditRequest(category: nil) } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editing) { request in
            CategoryEditView(category: request.category, nextOrder: (categories.map(\.order).max() ?? 0) + 1)
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ordered = categories
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, category) in ordered.enumerated() { category.order = index }
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(categories[index]) }
        try? context.save()
    }
}

struct CategoryEditRequest: Identifiable {
    let id = UUID()
    let category: EntryCategory?
}

struct CategoryEditView: View {
    let category: EntryCategory?
    let nextOrder: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(StoreManager.self) private var store
    @State private var name: String
    @State private var icon: String
    @State private var colorHex: String
    @State private var keywords: String
    @State private var budgetText: String

    init(category: EntryCategory?, nextOrder: Int) {
        self.category = category
        self.nextOrder = nextOrder
        _name = State(initialValue: category?.name ?? "")
        _icon = State(initialValue: category?.icon ?? "shippingbox.fill")
        _colorHex = State(initialValue: category?.colorHex ?? Theme.categoryColors[0])
        _keywords = State(initialValue: category?.keywords ?? "")
        _budgetText = State(initialValue: category.map { Money.inputString($0.monthlyBudget) } ?? "")
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 6)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        CategoryIcon(icon: icon, color: Color(hex: colorHex), size: 48)
                        TextField("Kategori adı", text: $name)
                            .font(.title3.weight(.semibold))
                    }
                }

                Section("Renk") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Theme.categoryColors, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 34, height: 34)
                                .overlay(Circle().strokeBorder(Color.primary, lineWidth: colorHex == hex ? 2.5 : 0).padding(-4))
                                .onTapGesture { colorHex = hex }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Simge") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Theme.categoryIcons, id: \.self) { symbol in
                            Image(systemName: symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .frame(width: 42, height: 42)
                                .foregroundStyle(icon == symbol ? Color(hex: colorHex) : Color.secondary)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(icon == symbol ? Color(hex: colorHex).opacity(0.18) : Color.chipBackground)
                                )
                                .onTapGesture { icon = symbol }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    TextField("ör. migros, a101, bim", text: $keywords, axis: .vertical)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Anahtar kelimeler")
                } footer: {
                    Text("Virgülle ayır. “250 migros” yazınca bu kategori seçilir.")
                }

                Section {
                    if store.isPro {
                        LabeledContent("Aylık bütçe") {
                            TextField("Yok", text: $budgetText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                    } else {
                        HStack {
                            Text("Aylık bütçe")
                            Spacer()
                            ProBadge()
                        }
                    }
                } footer: {
                    Text("Bütçenin %80'ine gelince ve aşınca bildirim alırsın.")
                }
            }
            .navigationTitle(category == nil ? "Yeni kategori" : "Kategoriyi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let budget = store.isPro ? (QuickParser.parseNumber(budgetText) ?? 0) : (category?.monthlyBudget ?? 0)
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        if let category {
            category.name = trimmedName
            category.icon = icon
            category.colorHex = colorHex
            category.keywords = keywords
            category.monthlyBudget = budget
        } else {
            context.insert(EntryCategory(name: trimmedName, icon: icon, colorHex: colorHex, order: nextOrder, keywords: keywords, monthlyBudget: budget))
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - Budgets

struct BudgetsView: View {
    @Environment(AppRouter.self) private var router
    @Environment(StoreManager.self) private var store
    @Environment(\.modelContext) private var context
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]
    @Query(sort: \Record.date, order: .reverse) private var records: [Record]
    @AppStorage(SettingsKey.monthlyBudget) private var monthlyBudget: Double = 0
    @State private var overallText = ""

    private var monthExpenses: [Record] { records.inMonth(.now).expenses }

    var body: some View {
        List {
            Section {
                LabeledContent("Aylık toplam bütçe") {
                    TextField("Yok", text: $overallText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .onChange(of: overallText) { _, value in
                            monthlyBudget = QuickParser.parseNumber(value) ?? 0
                        }
                }
                if monthlyBudget > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        BudgetBar(spent: monthExpenses.total, budget: monthlyBudget)
                        Text("Bu ay \(Money.format(monthExpenses.total)) / \(Money.format(monthlyBudget))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            } footer: {
                Text("Özet ekranında kalan tutarı ve günlük harcama hakkını gösterir.")
            }

            Section {
                if store.isPro {
                    ForEach(categories) { category in
                        CategoryBudgetRow(category: category, spent: monthExpenses.filter { $0.category?.uid == category.uid }.total)
                    }
                } else {
                    Button { router.showPaywall(.pro) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Kategori bütçeleri")
                                Text("Her kategoriye ayrı sınır ve uyarı")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ProBadge()
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Kategoriler")
            }
        }
        .navigationTitle("Bütçeler")
        .onAppear { overallText = Money.inputString(monthlyBudget) }
        .onDisappear { try? context.save() }
    }
}

private struct CategoryBudgetRow: View {
    @Bindable var category: EntryCategory
    let spent: Double
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CategoryIcon(icon: category.icon, color: category.color, size: 30)
                Text(category.name)
                Spacer()
                TextField("Yok", text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120)
                    .onChange(of: text) { _, value in
                        category.monthlyBudget = QuickParser.parseNumber(value) ?? 0
                    }
            }
            if category.monthlyBudget > 0 {
                BudgetBar(spent: spent, budget: category.monthlyBudget, color: category.color, height: 6)
                Text("\(Money.format(spent)) / \(Money.format(category.monthlyBudget))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .onAppear { text = Money.inputString(category.monthlyBudget) }
    }
}
