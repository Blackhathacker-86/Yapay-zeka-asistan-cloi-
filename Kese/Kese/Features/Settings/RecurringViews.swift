import SwiftData
import SwiftUI

/// Free plan: up to 3 recurring items. Pro: unlimited.
private let freeRecurringLimit = 3

struct RecurringListView: View {
    @Environment(AppRouter.self) private var router
    @Environment(StoreManager.self) private var store
    @Environment(\.modelContext) private var context
    @Query(sort: \RecurringItem.dayOfMonth) private var items: [RecurringItem]
    @Query private var categories: [EntryCategory]
    @State private var editing: RecurringEditRequest?

    private var monthlyExpense: Double { items.filter { $0.isActive && $0.kind == .expense }.reduce(0) { $0 + $1.amount } }
    private var monthlyIncome: Double { items.filter { $0.isActive && $0.kind == .income }.reduce(0) { $0 + $1.amount } }

    var body: some View {
        List {
            if !items.isEmpty {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Aylık sabit gider").font(.caption).foregroundStyle(.secondary)
                            Text(Money.format(monthlyExpense)).font(.headline)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Aylık sabit gelir").font(.caption).foregroundStyle(.secondary)
                            Text(Money.format(monthlyIncome)).font(.headline).foregroundStyle(Theme.positive)
                        }
                    }
                }
            }

            Section {
                if items.isEmpty {
                    EmptyStateView(icon: "arrow.triangle.2.circlepath", title: "Sabit ödeme yok",
                                   message: "Kira, fatura, abonelik veya maaş ekle; günü gelince otomatik kaydedilsin.")
                }
                ForEach(items) { item in
                    Button { editing = RecurringEditRequest(item: item) } label: {
                        row(for: item)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    for index in offsets { context.delete(items[index]) }
                    try? context.save()
                }
            } footer: {
                Text("Kayıtlar, ayın ilgili gününde uygulamayı ilk açtığında otomatik eklenir.")
            }
        }
        .navigationTitle("Sabit ödemeler")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: add) { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editing) { request in
            RecurringEditView(item: request.item)
        }
    }

    private func row(for item: RecurringItem) -> some View {
        let category = categories.first { $0.uid == item.categoryID }
        return HStack(spacing: 12) {
            if item.kind == .income {
                CategoryIcon(icon: "arrow.down.left", color: Theme.positive)
            } else {
                CategoryIcon(icon: category?.icon ?? "arrow.triangle.2.circlepath", color: category?.color ?? .gray)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.body.weight(.medium))
                Group {
                    if !item.isActive {
                        Text("Duraklatıldı")
                    } else if let next = RecurringEngine.nextDueDate(for: item) {
                        Text("Her ayın \(item.dayOfMonth). günü · sıradaki \(DateText.short(next))")
                    } else {
                        Text("Her ayın \(item.dayOfMonth). günü")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text((item.kind == .expense ? "−" : "+") + Money.format(item.amount))
                .font(.body.weight(.semibold))
                .foregroundStyle(item.kind == .expense ? Color.primary : Theme.positive)
        }
        .opacity(item.isActive ? 1 : 0.5)
        .contentShape(Rectangle())
    }

    private func add() {
        if !store.isPro && items.count >= freeRecurringLimit {
            router.showPaywall(.pro)
        } else {
            editing = RecurringEditRequest(item: nil)
        }
    }
}

struct RecurringEditRequest: Identifiable {
    let id = UUID()
    let item: RecurringItem?
}

struct RecurringEditView: View {
    let item: RecurringItem?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]
    @State private var title: String
    @State private var amountText: String
    @State private var kind: EntryKind
    @State private var categoryID: UUID?
    @State private var day: Int
    @State private var isActive: Bool
    @State private var startDate: Date

    init(item: RecurringItem?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _amountText = State(initialValue: item.map { Money.inputString($0.amount) } ?? "")
        _kind = State(initialValue: item?.kind ?? .expense)
        _categoryID = State(initialValue: item?.categoryID)
        _day = State(initialValue: item?.dayOfMonth ?? Calendar.current.component(.day, from: .now))
        _isActive = State(initialValue: item?.isActive ?? true)
        _startDate = State(initialValue: item?.startDate ?? .now)
    }

    private var amount: Double { QuickParser.parseNumber(amountText) ?? 0 }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty && amount > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Tür", selection: $kind) {
                        ForEach(EntryKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField(kind == .expense ? "Ad (ör. Netflix, ev kirası)" : "Ad (ör. Maaş)", text: $title)
                    LabeledContent("Tutar") {
                        TextField(Money.symbol, text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }

                if kind == .expense {
                    Section("Kategori") {
                        Picker("Kategori", selection: $categoryID) {
                            Text("Seçilmedi").tag(UUID?.none)
                            ForEach(categories) { category in
                                Label(category.name, systemImage: category.icon).tag(Optional(category.uid))
                            }
                        }
                    }
                }

                Section {
                    Stepper("Her ayın \(day). günü", value: $day, in: 1...31)
                    DatePicker("Başlangıç", selection: $startDate, displayedComponents: .date)
                        .environment(\.locale, TextNormalizer.turkish)
                    Toggle("Aktif", isOn: $isActive)
                } header: {
                    Text("Zamanlama")
                } footer: {
                    Text("29, 30 ve 31 seçilirse kısa aylarda ayın son günü kullanılır. Başlangıç geçmişteyse kaçırılan aylar da eklenir.")
                }
            }
            .navigationTitle(item == nil ? "Sabit ödeme ekle" : "Sabit ödemeyi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save).disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        if let item {
            let scheduleChanged = item.dayOfMonth != day || item.startDate.startOfDay != startDate.startOfDay
            item.title = trimmed
            item.amount = amount
            item.kind = kind
            item.categoryID = kind == .expense ? categoryID : nil
            item.dayOfMonth = day
            item.isActive = isActive
            item.startDate = startDate
            if scheduleChanged && startDate > .now { item.lastPostedPeriod = "" }
        } else {
            let newItem = RecurringItem(title: trimmed, amount: amount, kind: kind, categoryID: kind == .expense ? categoryID : nil, dayOfMonth: day, startDate: startDate)
            newItem.isActive = isActive
            context.insert(newItem)
        }
        try? context.save()
        RecurringEngine.run(context: context)
        dismiss()
    }
}

// MARK: - Installments (Pro)

struct InstallmentsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Record.date) private var records: [Record]
    @State private var groupToDelete: UUID?

    private struct Plan: Identifiable {
        let id: UUID
        let title: String
        let icon: String
        let color: Color
        let items: [Record]
        var total: Double { items.total }
        var paid: [Record] { items.filter { $0.date <= .now } }
        var remaining: Double { total - paid.total }
        var nextDate: Date? { items.first { $0.date > .now }?.date }
    }

    private var plans: [Plan] {
        let installments = records.filter { $0.installmentGroup != nil }
        return Dictionary(grouping: installments) { $0.installmentGroup! }
            .map { id, items in
                let first = items.sorted { $0.installmentIndex < $1.installmentIndex }
                return Plan(
                    id: id,
                    title: first.first?.title ?? "Taksit",
                    icon: first.first?.category?.icon ?? "creditcard.fill",
                    color: first.first?.category?.color ?? .gray,
                    items: first
                )
            }
            .sorted { $0.remaining > $1.remaining }
    }

    private var upcoming: [(month: Date, total: Double)] {
        let start = Date().startOfMonth
        return (0..<6).map { offset in
            let month = start.adding(months: offset)
            let total = records.filter { $0.installmentGroup != nil }.inMonth(month).total
            return (month: month, total: total)
        }
    }

    var body: some View {
        List {
            if plans.isEmpty {
                EmptyStateView(icon: "creditcard", title: "Taksitli harcama yok",
                               message: "Harcama eklerken Ödeme yöntemi → Kredi kartı → taksit sayısı seç.")
                    .listRowBackground(Color.clear)
            } else {
                Section("Önümüzdeki 6 ay") {
                    UpcomingChart(data: upcoming)
                        .frame(height: 160)
                        .padding(.vertical, 8)
                }

                Section("Taksitler") {
                    ForEach(plans) { plan in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                CategoryIcon(icon: plan.icon, color: plan.color, size: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(plan.title).font(.body.weight(.medium))
                                    Text("\(plan.paid.count)/\(plan.items.count) ödendi · toplam \(Money.format(plan.total))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Money.format(plan.remaining)).font(.body.weight(.semibold))
                                    Text("kalan").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            BudgetBar(spent: plan.paid.total, budget: plan.total, color: plan.color, height: 6)
                            if let next = plan.nextDate {
                                Text("Sıradaki taksit: \(DateText.shortWithYear(next))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                        .swipeActions {
                            Button(role: .destructive) { groupToDelete = plan.id } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Taksitler")
        .confirmationDialog("Bu taksitli harcamanın tüm taksitleri silinsin mi?", isPresented: Binding(
            get: { groupToDelete != nil },
            set: { if !$0 { groupToDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Tümünü sil", role: .destructive) {
                for record in records where record.installmentGroup == groupToDelete {
                    context.delete(record)
                }
                try? context.save()
                groupToDelete = nil
            }
        }
    }
}
