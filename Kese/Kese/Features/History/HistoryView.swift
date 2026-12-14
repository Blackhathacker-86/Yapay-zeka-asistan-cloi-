import SwiftData
import SwiftUI

enum HistoryPeriod: String, CaseIterable, Identifiable {
    case thisMonth = "Bu ay"
    case lastMonth = "Geçen ay"
    case lastThree = "Son 3 ay"
    case all = "Tümü"

    var id: String { rawValue }

    func range(now: Date = .now) -> (start: Date, end: Date)? {
        let month = now.startOfMonth
        switch self {
        case .thisMonth: return (month, month.endOfMonth)
        case .lastMonth: return (month.adding(months: -1), month)
        case .lastThree: return (month.adding(months: -2), month.endOfMonth)
        case .all: return nil
        }
    }
}

enum KindFilter: String, CaseIterable, Identifiable {
    case all = "Tümü"
    case expense = "Gider"
    case income = "Gelir"

    var id: String { rawValue }
}

struct HistoryView: View {
    @Environment(AppRouter.self) private var router
    @Environment(StoreManager.self) private var store
    @Environment(\.modelContext) private var context
    @Query(sort: \Record.date, order: .reverse) private var records: [Record]
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]

    @State private var search = ""
    @State private var period: HistoryPeriod = .thisMonth
    @State private var kindFilter: KindFilter = .all
    @State private var categoryID: UUID?

    /// Free plan shows this month and last month; older records need Pro.
    private var freeCutoff: Date { Date().startOfMonth.adding(months: -1) }

    private var matching: [Record] {
        let query = TextNormalizer.normalize(search)
        let range = period.range()
        return records.filter { record in
            if let range, !(record.date >= range.start && record.date < range.end) { return false }
            switch kindFilter {
            case .expense where !record.isExpense: return false
            case .income where record.isExpense: return false
            default: break
            }
            if let categoryID, record.category?.uid != categoryID { return false }
            if !query.isEmpty {
                let haystack = TextNormalizer.normalize("\(record.note) \(record.category?.name ?? "") \(record.paymentMethod?.title ?? "")")
                if !haystack.contains(query) { return false }
            }
            return true
        }
    }

    private var visible: [Record] {
        store.isPro ? matching : matching.filter { $0.date >= freeCutoff }
    }

    private var lockedCount: Int { matching.count - visible.count }

    private var groups: [(day: Date, items: [Record])] {
        Dictionary(grouping: visible) { $0.date.startOfDay }
            .sorted { $0.key > $1.key }
            .map { (day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    filters
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                if !visible.isEmpty {
                    Section {
                        HStack {
                            totalLabel("Gider", visible.expenseTotal, .primary)
                            Spacer()
                            totalLabel("Gelir", visible.incomeTotal, Theme.positive)
                            Spacer()
                            totalLabel("Kayıt", Double(visible.count), .secondary, isCount: true)
                        }
                    }
                }

                if groups.isEmpty && lockedCount == 0 {
                    EmptyStateView(icon: "tray", title: search.isEmpty ? "Bu dönemde kayıt yok" : "Sonuç bulunamadı")
                        .listRowBackground(Color.clear)
                }

                ForEach(groups, id: \.day) { group in
                    Section {
                        ForEach(group.items) { record in
                            Button { router.edit(record) } label: {
                                RecordRow(record: record)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { delete(record) } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text(DateText.day(group.day))
                            Spacer()
                            let dayExpense = group.items.expenseTotal
                            if dayExpense > 0 {
                                Text("−\(Money.format(dayExpense))").monospacedDigit()
                            }
                        }
                    }
                }

                if lockedCount > 0 {
                    Section {
                        Button { router.showPaywall(.pro) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "lock.fill")
                                    .foregroundStyle(.tint)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(lockedCount) eski kayıt daha var")
                                        .font(.body.weight(.semibold))
                                    Text("İki aydan eski kayıtları Pro ile görebilirsin.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                ProBadge()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.pageBackground)
            .searchable(text: $search, prompt: "Not veya kategori ara (ör. migros)")
            .navigationTitle("Geçmiş")
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(HistoryPeriod.allCases) { option in
                        Chip(title: option.rawValue, isSelected: period == option) { period = option }
                    }
                }
            }
            .scrollIndicators(.hidden)

            Picker("Tür", selection: $kindFilter) {
                ForEach(KindFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if kindFilter != .income {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(categories) { item in
                            Chip(title: item.name, icon: item.icon, iconColor: item.color, isSelected: categoryID == item.uid) {
                                categoryID = categoryID == item.uid ? nil : item.uid
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func totalLabel(_ title: String, _ value: Double, _ color: Color, isCount: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(isCount ? "\(Int(value))" : Money.format(value))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }

    private func delete(_ record: Record) {
        withAnimation {
            context.delete(record)
            try? context.save()
        }
    }
}

#Preview {
    HistoryView()
        .environment(AppRouter.shared)
        .environment(StoreManager.shared)
        .modelContainer(Persistence.preview)
        .preferredColorScheme(.dark)
}
