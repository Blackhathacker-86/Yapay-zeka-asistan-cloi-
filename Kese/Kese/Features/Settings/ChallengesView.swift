import SwiftData
import SwiftUI

struct ChallengesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Challenge.startDate, order: .reverse) private var challenges: [Challenge]
    @Query(sort: \Record.date, order: .reverse) private var records: [Record]
    @Query private var categories: [EntryCategory]
    @State private var showNew = false

    private var active: [Challenge] { challenges.filter { $0.status(records: records) == .active } }
    private var finished: [Challenge] { challenges.filter { $0.status(records: records) != .active } }
    private var wins: Int { finished.filter { $0.status(records: records) == .succeeded }.count }

    var body: some View {
        List {
            Section {
                HStack(spacing: 0) {
                    stat(value: "\(active.count)", label: "Aktif", icon: "flag.fill", color: .blue)
                    stat(value: "\(wins)", label: "Kazanılan", icon: "trophy.fill", color: .yellow)
                    stat(value: "\(bestStreak)", label: "En iyi seri", icon: "flame.fill", color: .orange)
                }
                .padding(.vertical, 6)
            }

            Section("Aktif") {
                if active.isEmpty {
                    Text("Aktif meydan okuman yok. Sağ üstteki + ile başla.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(active) { challenge in
                    ChallengeRow(challenge: challenge, records: records, categoryName: categoryName(for: challenge))
                }
                .onDelete { offsets in delete(offsets.map { active[$0] }) }
            }

            if !finished.isEmpty {
                Section("Geçmiş") {
                    ForEach(finished) { challenge in
                        ChallengeRow(challenge: challenge, records: records, categoryName: categoryName(for: challenge))
                    }
                    .onDelete { offsets in delete(offsets.map { finished[$0] }) }
                }
            }
        }
        .navigationTitle("Meydan okumalar")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNew = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showNew) {
            NewChallengeView()
        }
    }

    /// Longest run of consecutive successful challenges.
    private var bestStreak: Int {
        var best = 0
        var current = 0
        for challenge in finished.sorted(by: { $0.startDate < $1.startDate }) {
            if challenge.status(records: records) == .succeeded {
                current += 1
                best = max(best, current)
            } else {
                current = 0
            }
        }
        return best
    }

    private func categoryName(for challenge: Challenge) -> String {
        guard let id = challenge.categoryID else { return "Tüm harcamalar" }
        return categories.first { $0.uid == id }?.name ?? "Silinmiş kategori"
    }

    private func stat(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).font(.title2.weight(.bold))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func delete(_ items: [Challenge]) {
        for item in items { context.delete(item) }
        try? context.save()
    }
}

private struct ChallengeRow: View {
    let challenge: Challenge
    let records: [Record]
    let categoryName: String

    var body: some View {
        let status = challenge.status(records: records)
        let spent = challenge.spent(in: records)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(challenge.title).font(.body.weight(.semibold))
                Spacer()
                Label(status.title, systemImage: icon(for: status))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color(for: status))
            }
            Text(challenge.limitAmount > 0
                 ? "\(categoryName) · \(Money.format(spent)) / \(Money.format(challenge.limitAmount))"
                 : "\(categoryName) · hiç harcama yok")
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: status == .active ? challenge.progress() : 1)
                .tint(color(for: status))
            Text(status == .active
                 ? "\(challenge.daysLeft()) gün kaldı · bitiş \(DateText.short(challenge.endDate))"
                 : "\(DateText.short(challenge.start)) – \(DateText.short(challenge.endDate.adding(days: -1)))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func icon(for status: ChallengeStatus) -> String {
        switch status {
        case .active: return "hourglass"
        case .succeeded: return "trophy.fill"
        case .failed: return "xmark.circle.fill"
        }
    }

    private func color(for status: ChallengeStatus) -> Color {
        switch status {
        case .active: return .blue
        case .succeeded: return Theme.positive
        case .failed: return Theme.negative
        }
    }
}

struct NewChallengeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]
    @State private var title = ""
    @State private var categoryID: UUID?
    @State private var limitText = ""
    @State private var days = 7

    private struct Preset: Identifiable {
        let id = UUID()
        let title: String
        let category: String?
        let limit: Double
        let days: Int
    }

    private let presets: [Preset] = [
        Preset(title: "7 gün dışarıdan yemek yok", category: "Yemek", limit: 0, days: 7),
        Preset(title: "30 gün yeni kıyafet yok", category: "Giyim", limit: 0, days: 30),
        Preset(title: "Bu hafta eğlenceye en fazla 500", category: "Eğlence", limit: 500, days: 7),
        Preset(title: "3 gün sıfır harcama", category: nil, limit: 0, days: 3),
        Preset(title: "14 gün taksi yok", category: "Ulaşım", limit: 0, days: 14)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Hazır hedefler") {
                    ForEach(presets) { preset in
                        Button {
                            title = preset.title
                            categoryID = preset.category.flatMap { name in categories.first { $0.name == name }?.uid }
                            limitText = preset.limit > 0 ? Money.inputString(preset.limit) : ""
                            days = preset.days
                        } label: {
                            HStack {
                                Text(preset.title)
                                Spacer()
                                if title == preset.title {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("Hedef") {
                    TextField("Başlık", text: $title)
                    Picker("Kategori", selection: $categoryID) {
                        Text("Tüm harcamalar").tag(UUID?.none)
                        ForEach(categories) { category in
                            Label(category.name, systemImage: category.icon).tag(Optional(category.uid))
                        }
                    }
                    LabeledContent("Harcama sınırı") {
                        TextField("0 = hiç", text: $limitText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    Stepper("\(days) gün", value: $days, in: 1...90)
                }
            }
            .navigationTitle("Yeni meydan okuma")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Başla") {
                        context.insert(Challenge(
                            title: title.trimmingCharacters(in: .whitespaces),
                            categoryID: categoryID,
                            limitAmount: QuickParser.parseNumber(limitText) ?? 0,
                            durationDays: days
                        ))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
