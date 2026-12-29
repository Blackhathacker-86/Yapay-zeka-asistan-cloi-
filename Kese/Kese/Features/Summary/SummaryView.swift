import Charts
import SwiftData
import SwiftUI

enum SummaryRoute: Hashable {
    case recurring, challenges, quickSetup, budgets
}

struct SummaryView: View {
    @Environment(AppRouter.self) private var router
    @Environment(StoreManager.self) private var store
    @Query(sort: \Record.date, order: .reverse) private var records: [Record]
    @AppStorage(SettingsKey.monthlyBudget) private var monthlyBudget: Double = 0
    @AppStorage(SettingsKey.quickSetupDismissed) private var setupDismissed = false
    @AppStorage(SettingsKey.quickSetupDone) private var setupDone = ""
    @State private var month = Date().startOfMonth

    private var monthRecords: [Record] { records.inMonth(month) }
    private var expense: Double { monthRecords.expenseTotal }
    private var income: Double { monthRecords.incomeTotal }
    private var isCurrentMonth: Bool { month.isSameMonth(as: .now) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    heroCard
                    if !setupDismissed, QuickSetupStep.doneCount(in: setupDone) < QuickSetupStep.allCases.count {
                        setupBanner
                    }
                    totalsRow
                    if monthRecords.isEmpty {
                        EmptyStateView(
                            icon: "tray",
                            title: isCurrentMonth ? "Bu ay henüz kayıt yok" : "Bu ayda kayıt yok",
                            message: "Siri'ye “Kese ile harcama ekle” diyerek ya da + ile ilk harcamanı ekleyebilirsin."
                        )
                        .card()
                    } else {
                        CategoryBreakdownCard(records: monthRecords)
                        insightsCard
                        recentCard
                    }
                    linksCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Color.pageBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SummaryRoute.self) { route in
                switch route {
                case .recurring: RecurringListView()
                case .challenges: ChallengesView()
                case .quickSetup: QuickSetupView()
                case .budgets: BudgetsView()
                }
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                withAnimation(.snappy) { month = month.adding(months: -1) }
            } label: {
                Image(systemName: "chevron.left").font(.title3.weight(.semibold))
            }

            Text(DateText.monthYear(month))
                .font(.title3.weight(.bold))
                .contentTransition(.numericText())
                .frame(minWidth: 140)

            Button {
                withAnimation(.snappy) { month = month.adding(months: 1) }
            } label: {
                Image(systemName: "chevron.right").font(.title3.weight(.semibold))
            }
            .disabled(isCurrentMonth)

            Spacer()

            Button {
                router.openAdd()
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Color.cardBackground))
            }
            .accessibilityLabel("Kayıt ekle")
        }
        .padding(.top, 8)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(isCurrentMonth ? "Bu ay harcanan" : "Harcanan")
            Text(Money.format(expense))
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            if monthlyBudget > 0 {
                VStack(alignment: .leading, spacing: 8) {
                    BudgetBar(spent: expense, budget: monthlyBudget)
                    HStack {
                        let left = monthlyBudget - expense
                        Text(left >= 0 ? "\(Money.format(left)) kaldı" : "\(Money.format(-left)) aşıldı")
                            .foregroundStyle(left >= 0 ? Color.secondary : Theme.negative)
                        Spacer()
                        Text("Bütçe \(Money.format(monthlyBudget))")
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote.weight(.medium))
                    if isCurrentMonth, monthlyBudget - expense > 0 {
                        Text("Günlük hakkın: \(Money.format(dailyAllowance))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                NavigationLink(value: SummaryRoute.budgets) {
                    Label("Aylık bütçe belirle", systemImage: "target")
                        .font(.footnote.weight(.semibold))
                }
            }

            Button("Harcama Ekle") { router.openAdd() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
        }
        .card(padding: 20)
    }

    private var dailyAllowance: Double {
        let calendar = Calendar.current
        let today = calendar.component(.day, from: .now)
        let length = calendar.range(of: .day, in: .month, for: .now)?.count ?? 30
        let daysLeft = max(length - today + 1, 1)
        return max(monthlyBudget - expense, 0) / Double(daysLeft)
    }

    private var setupBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.tap.fill")
                .font(.title2)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Hızlı eklemeyi kur")
                    .font(.body.weight(.semibold))
                Text("Siri, arkaya dokunma, Eylem Düğmesi · \(QuickSetupStep.doneCount(in: setupDone))/\(QuickSetupStep.allCases.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            NavigationLink(value: SummaryRoute.quickSetup) {
                Text("Kur").font(.body.weight(.semibold))
            }
            Button {
                withAnimation { setupDismissed = true }
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Gizle")
        }
        .card()
    }

    private var totalsRow: some View {
        HStack(spacing: 10) {
            totalTile(title: "Gelir", value: income, color: Theme.positive)
            totalTile(title: "Gider", value: expense, color: .primary)
            totalTile(title: "Kalan", value: income - expense, color: income - expense < 0 ? Theme.negative : .primary)
        }
    }

    private func totalTile(title: String, value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(title)
            Text(Money.format(value))
                .font(.headline.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .card(padding: 14)
    }

    @ViewBuilder
    private var insightsCard: some View {
        let insights = InsightEngine.insights(records: records, month: month, monthlyBudget: monthlyBudget)
        if !insights.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionLabel("Öngörüler")
                    Spacer()
                    if !store.isPro { ProBadge() }
                }
                ForEach(Array(insights.enumerated()), id: \.element.id) { index, insight in
                    let locked = !store.isPro && index > 0
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: insight.icon)
                            .font(.title3)
                            .foregroundStyle(color(for: insight.tone))
                        Text(insight.text)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .blur(radius: locked ? 5 : 0)
                    .overlay {
                        if locked {
                            Button { router.showPaywall(.pro) } label: {
                                Label("Pro ile gör", systemImage: "lock.fill")
                                    .font(.footnote.weight(.semibold))
                            }
                        }
                    }
                }
            }
            .card()
        }
    }

    private func color(for tone: Insight.Tone) -> Color {
        switch tone {
        case .good: return Theme.positive
        case .bad: return .orange
        case .neutral: return .secondary
        }
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel("Son kayıtlar")
                Spacer()
                Button("Tümünü gör") { router.tab = .history }
                    .font(.footnote.weight(.semibold))
            }
            ForEach(monthRecords.prefix(5)) { record in
                Button { router.edit(record) } label: {
                    RecordRow(record: record, showDate: true)
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private var linksCard: some View {
        VStack(spacing: 0) {
            NavigationLink(value: SummaryRoute.recurring) {
                MenuRow(icon: "arrow.triangle.2.circlepath", title: "Sabit ödemeler", subtitle: "Kira, fatura, abonelik, maaş")
                    .padding(.vertical, 10)
            }
            Divider().padding(.leading, 52)
            NavigationLink(value: SummaryRoute.challenges) {
                MenuRow(icon: "flag.checkered", title: "Meydan okumalar", subtitle: "“7 gün dışarıdan yemek yok” gibi hedefler")
                    .padding(.vertical, 10)
            }
            if !store.isPro {
                Divider().padding(.leading, 52)
                Button { router.showPaywall(.pro) } label: {
                    MenuRow(icon: "sparkles", title: "Pro ile daha fazlası", subtitle: "Taksit takibi, yıllık rapor, öngörüler", pro: true)
                        .padding(.vertical, 10)
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).fill(Color.cardBackground))
    }
}

// MARK: - Category donut + list

struct CategoryBreakdownCard: View {
    let records: [Record]

    var body: some View {
        let slices = records.categorySlices()
        let total = slices.reduce(0) { $0 + $1.total }

        VStack(alignment: .leading, spacing: 16) {
            SectionLabel("Kategoriler")

            ZStack {
                Chart(slices) { slice in
                    SectorMark(
                        angle: .value("Tutar", slice.total),
                        innerRadius: .ratio(0.64),
                        angularInset: 1.5
                    )
                    .cornerRadius(5)
                    .foregroundStyle(slice.color)
                }
                .chartLegend(.hidden)
                .frame(height: 200)

                VStack(spacing: 2) {
                    Text("Toplam")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Money.format(total))
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: 120)
            }

            VStack(spacing: 14) {
                ForEach(slices) { slice in
                    VStack(spacing: 6) {
                        HStack(spacing: 10) {
                            CategoryIcon(icon: slice.icon, color: slice.color, size: 32)
                            Text(slice.name)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(Money.format(slice.total))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                Text(slice.budget > 0
                                     ? "\(Money.percent(slice.total / slice.budget)) / \(Money.format(slice.budget))"
                                     : Money.percent(total > 0 ? slice.total / total : 0))
                                    .font(.caption)
                                    .foregroundStyle(slice.budget > 0 && slice.total > slice.budget ? Theme.negative : .secondary)
                            }
                        }
                        if slice.budget > 0 {
                            BudgetBar(spent: slice.total, budget: slice.budget, color: slice.color, height: 6)
                        }
                    }
                }
            }
        }
        .card()
    }
}

#Preview {
    SummaryView()
        .environment(AppRouter.shared)
        .environment(StoreManager.shared)
        .modelContainer(Persistence.preview)
        .preferredColorScheme(.dark)
}
