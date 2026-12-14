import SwiftData
import SwiftUI

struct AddEntryView: View {
    let request: AddRequest

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(StoreManager.self) private var store
    @Query(sort: \EntryCategory.order) private var categories: [EntryCategory]

    @State private var kind: EntryKind
    @State private var quickText: String
    @State private var amountText: String
    @State private var category: EntryCategory?
    @State private var date: Date
    @State private var note: String
    @State private var paymentMethod: PaymentMethod?
    @State private var installments = 1
    @State private var showPaymentOptions = false
    @State private var showDatePicker = false
    @State private var paywall: PaywallTier?
    @State private var confirmDelete = false
    @FocusState private var focus: Field?

    private enum Field { case quick, amount, note }

    init(request: AddRequest) {
        self.request = request
        let editing = request.editing
        _kind = State(initialValue: editing?.kind ?? request.kind)
        _quickText = State(initialValue: request.prefill ?? "")
        _amountText = State(initialValue: editing.map { Money.inputString($0.amount) } ?? "")
        _category = State(initialValue: editing?.category)
        _date = State(initialValue: editing?.date ?? .now)
        _note = State(initialValue: editing?.note ?? "")
        _paymentMethod = State(initialValue: editing?.paymentMethod)
        _showPaymentOptions = State(initialValue: editing?.paymentMethod != nil)
    }

    private var isEditing: Bool { request.editing != nil }
    private var amount: Double { QuickParser.parseNumber(amountText) ?? 0 }
    private var canSave: Bool { amount > 0 && (kind == .income || category != nil) }

    private var navigationTitle: String {
        if isEditing { return kind == .expense ? "Harcamayı düzenle" : "Geliri düzenle" }
        return kind == .expense ? "Harcama Ekle" : "Gelir Ekle"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !isEditing {
                        Picker("Tür", selection: $kind.animation(.snappy)) {
                            ForEach(EntryKind.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.large)
                    }

                    if kind == .expense && !isEditing {
                        field("Hızlı yaz") {
                            TextField("ör. 250 market  ·  dün 90 kahve", text: $quickText)
                                .focused($focus, equals: .quick)
                                .submitLabel(.done)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .inputField()
                                .onChange(of: quickText) { _, newValue in applyQuickText(newValue) }
                        }
                    }

                    field(kind == .expense ? "Ne kadar harcadın?" : "Ne kadar geldi?") {
                        amountField
                    }

                    if kind == .expense {
                        field("Nereye harcadın?") {
                            FlowLayout(spacing: 10) {
                                ForEach(categories) { item in
                                    Chip(title: item.name, icon: item.icon, iconColor: item.color, isSelected: category?.uid == item.uid) {
                                        Haptics.tap()
                                        category = item
                                    }
                                }
                            }
                        }
                        paymentSection
                    }

                    field("Ne zaman?") {
                        dateChips
                        Text(DateText.full(date))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    field(kind == .expense ? "Not (isteğe bağlı)" : "Açıklama") {
                        TextField(kind == .expense ? "ör. Migros haftalık" : "ör. Maaş, kira geliri", text: $note)
                            .focused($focus, equals: .note)
                            .submitLabel(.done)
                            .inputField()
                    }

                    Button(isEditing ? "Değişiklikleri kaydet" : "Kaydet", action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!canSave)

                    if isEditing {
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Text("Kaydı sil").frame(maxWidth: .infinity)
                        }
                        .font(.headline)
                        .padding(.top, -6)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.pageBackground)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Bitti") { focus = nil }
                }
            }
            .sheet(isPresented: $showDatePicker) {
                DatePickerSheet(date: $date)
            }
            .sheet(item: $paywall) { tier in
                PaywallView(initialTier: tier)
            }
            .confirmationDialog("Bu kayıt silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Sil", role: .destructive, action: deleteRecord)
            }
            .onAppear {
                if category == nil, let name = request.categoryName {
                    category = categories.first(where: { $0.name == name })
                }
                if let prefill = request.prefill, !prefill.isEmpty {
                    applyQuickText(prefill)
                } else if !isEditing {
                    focus = .amount
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Pieces

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            content()
        }
    }

    private var amountField: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(Money.symbol)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            TextField("0", text: $amountText)
                .keyboardType(.decimalPad)
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .focused($focus, equals: .amount)
                .onChange(of: amountText) { _, newValue in
                    let filtered = newValue.filter { $0.isNumber || $0 == "," || $0 == "." }
                    if filtered != newValue { amountText = filtered }
                }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.cardBackground))
        .overlay {
            if focus == .amount {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.tint, lineWidth: 1.5)
            } else {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            }
        }
        .onTapGesture { focus = .amount }
    }

    private var dateChips: some View {
        let today = Date()
        let options: [(String, Int)] = [("Bugün", 0), ("Dün", -1), ("2 gün önce", -2)]
        let calendar = Calendar.current
        let matchesQuick = options.contains { calendar.isDate(date, inSameDayAs: today.adding(days: $0.1)) }

        return FlowLayout(spacing: 10) {
            ForEach(options, id: \.1) { option in
                Chip(title: option.0, isSelected: calendar.isDate(date, inSameDayAs: today.adding(days: option.1))) {
                    setDay(offset: option.1)
                }
            }
            Chip(title: "Diğer", icon: "calendar", isSelected: !matchesQuick) {
                showDatePicker = true
            }
        }
    }

    @ViewBuilder
    private var paymentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                if store.isPro {
                    withAnimation(.snappy) { showPaymentOptions.toggle() }
                } else {
                    paywall = .pro
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: paymentMethod?.icon ?? "creditcard")
                        .foregroundStyle(.secondary)
                    Text(paymentSummary)
                        .foregroundStyle(.primary)
                    Spacer()
                    if store.isPro {
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(showPaymentOptions ? 180 : 0))
                    } else {
                        ProBadge()
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showPaymentOptions && store.isPro {
                FlowLayout(spacing: 10) {
                    ForEach(PaymentMethod.allCases) { method in
                        Chip(title: method.title, icon: method.icon, isSelected: paymentMethod == method) {
                            paymentMethod = paymentMethod == method ? nil : method
                            if paymentMethod != .creditCard { installments = 1 }
                        }
                    }
                }

                if paymentMethod == .creditCard && !isEditing {
                    VStack(alignment: .leading, spacing: 6) {
                        Stepper(value: $installments, in: 1...36) {
                            Text(installments == 1 ? "Tek çekim" : "\(installments) taksit")
                                .font(.body.weight(.medium))
                        }
                        if installments > 1, amount > 0 {
                            Text("Aylık \(Money.format(amount / Double(installments))) · ilk taksit seçilen tarihte, sonrakiler her ay aynı gün")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .inputField()
                }
            }
        }
    }

    private var paymentSummary: String {
        guard let paymentMethod else { return "Ödeme yöntemi ve taksit" }
        if paymentMethod == .creditCard && installments > 1 {
            return "\(paymentMethod.title) · \(installments) taksit"
        }
        return paymentMethod.title
    }

    // MARK: Actions

    private func setDay(offset: Int) {
        let calendar = Calendar.current
        let now = Date()
        let target = now.adding(days: offset)
        let time = calendar.dateComponents([.hour, .minute], from: now)
        date = calendar.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: target) ?? target
    }

    private func applyQuickText(_ text: String) {
        let parsed = QuickParser.parse(text, categories: categories)
        if let value = parsed.amount { amountText = Money.inputString(value) }
        if parsed.kind == .income, kind != .income {
            kind = .income
        }
        if let parsedCategory = parsed.category { category = parsedCategory }
        if let parsedDate = parsed.date {
            let offset = Calendar.current.dateComponents([.day], from: Date().startOfDay, to: parsedDate.startOfDay).day ?? 0
            setDay(offset: offset)
        }
        note = parsed.note
    }

    private func save() {
        let total = (amount * 100).rounded() / 100
        guard total > 0 else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedCategory = kind == .expense ? category : nil
        var savedRecord: Record?

        if let record = request.editing {
            record.amount = total
            record.kind = kind
            record.category = selectedCategory
            record.date = date
            record.note = trimmedNote
            record.paymentMethod = kind == .expense ? paymentMethod : nil
            savedRecord = record
        } else if kind == .expense, paymentMethod == .creditCard, installments > 1 {
            let group = UUID()
            let part = (total / Double(installments) * 100).rounded(.down) / 100
            for index in 0..<installments {
                let isLast = index == installments - 1
                let value = isLast ? ((total - part * Double(installments - 1)) * 100).rounded() / 100 : part
                let record = Record(amount: value, kind: .expense, date: date.adding(months: index), note: trimmedNote, category: selectedCategory)
                record.paymentMethod = .creditCard
                record.installmentGroup = group
                record.installmentIndex = index + 1
                record.installmentTotal = installments
                context.insert(record)
                if index == 0 { savedRecord = record }
            }
        } else {
            let record = Record(amount: total, kind: kind, date: date, note: trimmedNote, category: selectedCategory)
            record.paymentMethod = kind == .expense ? paymentMethod : nil
            context.insert(record)
            savedRecord = record
        }

        try? context.save()
        if let savedRecord {
            NotificationService.shared.checkBudgets(after: savedRecord, context: context)
        }
        Haptics.success()
        dismiss()
    }

    private func deleteRecord() {
        guard let record = request.editing else { return }
        context.delete(record)
        try? context.save()
        dismiss()
    }
}

struct DatePickerSheet: View {
    @Binding var date: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DatePicker("Tarih", selection: $date, in: ...Date.now.adding(days: 365), displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.graphical)
                .environment(\.locale, TextNormalizer.turkish)
                .padding()
                .navigationTitle("Tarih seç")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Tamam") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    AddEntryView(request: AddRequest())
        .environment(StoreManager.shared)
        .modelContainer(Persistence.preview)
        .preferredColorScheme(.dark)
}
