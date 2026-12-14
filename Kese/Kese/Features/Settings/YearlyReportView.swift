import Charts
import SwiftData
import SwiftUI

struct YearlyReportView: View {
    @Query(sort: \Record.date) private var records: [Record]
    @State private var year = Calendar.current.component(.year, from: .now)

    private struct MonthTotals: Identifiable {
        let month: Date
        let income: Double
        let expense: Double
        var id: Date { month }
    }

    private var yearStart: Date {
        Calendar.current.date(from: DateComponents(year: year, month: 1, day: 1)) ?? .now
    }

    private var yearRecords: [Record] {
        records.between(yearStart, yearStart.adding(months: 12))
    }

    private var months: [MonthTotals] {
        (0..<12).map { offset in
            let month = yearStart.adding(months: offset)
            let items = records.inMonth(month)
            return MonthTotals(month: month, income: items.incomeTotal, expense: items.expenseTotal)
        }
    }

    var body: some View {
        let income = yearRecords.incomeTotal
        let expense = yearRecords.expenseTotal
        let saved = income - expense
        let activeMonths = months.filter { $0.expense > 0 }

        List {
            Section {
                HStack {
                    Button { year -= 1 } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(String(year)).font(.title2.weight(.bold))
                    Spacer()
                    Button { year += 1 } label: { Image(systemName: "chevron.right") }
                        .disabled(year >= Calendar.current.component(.year, from: .now))
                }
                .buttonStyle(.borderless)
                .font(.title3.weight(.semibold))
            }

            Section {
                LabeledContent("Toplam gelir") { Text(Money.format(income)).foregroundStyle(Theme.positive) }
                LabeledContent("Toplam gider", value: Money.format(expense))
                LabeledContent("Birikim") {
                    Text(Money.signed(saved)).foregroundStyle(saved >= 0 ? Theme.positive : Theme.negative)
                }
                if income > 0 {
                    LabeledContent("Birikim oranı", value: Money.percent(max(saved, 0) / income))
                }
                if !activeMonths.isEmpty {
                    LabeledContent("Aylık ortalama gider", value: Money.format(expense / Double(activeMonths.count)))
                }
            }

            Section("Ay ay") {
                Chart {
                    ForEach(months) { item in
                        BarMark(x: .value("Ay", DateText.monthShort(item.month)), y: .value("Tutar", item.income))
                            .foregroundStyle(by: .value("Tür", "Gelir"))
                            .position(by: .value("Tür", "Gelir"))
                        BarMark(x: .value("Ay", DateText.monthShort(item.month)), y: .value("Tutar", item.expense))
                            .foregroundStyle(by: .value("Tür", "Gider"))
                            .position(by: .value("Tür", "Gider"))
                    }
                }
                .chartForegroundStyleScale(["Gelir": Theme.positive, "Gider": Theme.negative])
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(compact(amount))
                            }
                        }
                    }
                }
                .frame(height: 220)
                .padding(.vertical, 8)
            }

            if let best = activeMonths.min(by: { $0.expense < $1.expense }),
               let worst = activeMonths.max(by: { $0.expense < $1.expense }),
               activeMonths.count > 1 {
                Section("Öne çıkanlar") {
                    LabeledContent("En az harcanan ay", value: "\(DateText.monthYear(best.month)) · \(Money.format(best.expense))")
                    LabeledContent("En çok harcanan ay", value: "\(DateText.monthYear(worst.month)) · \(Money.format(worst.expense))")
                }
            }

            let slices = yearRecords.categorySlices()
            if !slices.isEmpty {
                Section("Kategoriler") {
                    ForEach(slices) { slice in
                        HStack(spacing: 12) {
                            CategoryIcon(icon: slice.icon, color: slice.color, size: 32)
                            Text(slice.name)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(Money.format(slice.total)).font(.subheadline.weight(.semibold))
                                Text(Money.percent(expense > 0 ? slice.total / expense : 0))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Yıllık rapor")
    }

    private func compact(_ value: Double) -> String {
        if value >= 1_000_000 { return "\(Int(value / 1_000_000))M" }
        if value >= 1_000 { return "\(Int(value / 1_000))B" }
        return "\(Int(value))"
    }
}

/// Bar chart of installment load for the coming months.
struct UpcomingChart: View {
    let data: [(month: Date, total: Double)]

    var body: some View {
        Chart {
            ForEach(data, id: \.month) { item in
                BarMark(x: .value("Ay", DateText.monthShort(item.month)), y: .value("Tutar", item.total))
                    .foregroundStyle(.tint)
                    .cornerRadius(6)
                    .annotation(position: .top) {
                        if item.total > 0 {
                            Text(Money.format(item.total.rounded()))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
            }
        }
        .chartYAxis(.hidden)
    }
}
