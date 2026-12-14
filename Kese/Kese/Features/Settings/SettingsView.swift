import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum SettingsRoute: Hashable {
    case categories, budgets, recurring, installments, challenges, yearlyReport, quickSetup, accent, currency
}

struct SettingsView: View {
    @Environment(AppRouter.self) private var router
    @Environment(StoreManager.self) private var store
    @Environment(\.modelContext) private var context
    @Query private var categories: [EntryCategory]

    @AppStorage(SettingsKey.appearance) private var appearance = "dark"
    @AppStorage(SettingsKey.currency) private var currency = "TRY"
    @AppStorage(SettingsKey.monthlyBudget) private var monthlyBudget: Double = 0
    @AppStorage(SettingsKey.faceIDEnabled) private var faceIDEnabled = false
    @AppStorage(SettingsKey.notificationsEnabled) private var notificationsEnabled = false
    @AppStorage(SettingsKey.eveningReminder) private var eveningReminder = false
    @AppStorage(SettingsKey.eveningReminderMinutes) private var eveningMinutes = 21 * 60
    @AppStorage(SettingsKey.weeklySummary) private var weeklySummary = false
    @AppStorage(SettingsKey.monthlyReport) private var monthlyReport = false
    @AppStorage(SettingsKey.quickSetupDone) private var setupDone = ""
    @AppStorage(SettingsKey.lastBackup) private var lastBackup: Double = 0

    @State private var shareItem: ShareItem?
    @State private var showImporter = false
    @State private var pendingRestoreURL: URL?
    @State private var confirmDeleteAll = false
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if !store.isPro {
                    Section {
                        Button { router.showPaywall(.pro) } label: {
                            MenuRow(icon: "sparkles", title: "Kese Pro'ya geç", subtitle: "Taksit, ödeme yöntemi, yıllık rapor, öngörüler")
                        }
                    }
                }

                Section("Hızlı ekleme") {
                    NavigationLink(value: SettingsRoute.quickSetup) {
                        MenuRow(icon: "hand.tap.fill", title: "Kurulum", subtitle: "Siri, arkaya dokunma, Eylem Düğmesi",
                                trailing: "\(QuickSetupStep.doneCount(in: setupDone))/\(QuickSetupStep.allCases.count)")
                    }
                }

                appearanceSection
                managementSection
                notificationSection
                backupSection

                Section("Veriler") {
                    Button(role: .destructive) { confirmDeleteAll = true } label: {
                        Text("Tüm verileri sil").frame(maxWidth: .infinity)
                    }
                }

                #if DEBUG
                developerSection
                #endif

                Section {
                    EmptyView()
                } footer: {
                    Text("Kese \(appVersion) · Verilerin yalnızca bu cihazda saklanır.")
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
            .navigationTitle("Ayarlar")
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .categories: CategoriesView()
                case .budgets: BudgetsView()
                case .recurring: RecurringListView()
                case .installments: InstallmentsView()
                case .challenges: ChallengesView()
                case .yearlyReport: YearlyReportView()
                case .quickSetup: QuickSetupView()
                case .accent: AccentPickerView()
                case .currency: CurrencyPickerView()
                }
            }
            .sheet(item: $shareItem) { item in
                ShareSheet(items: [item.url])
                    .presentationDetents([.medium, .large])
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result { pendingRestoreURL = url }
            }
            .confirmationDialog("Yedekten geri yüklensin mi?", isPresented: Binding(
                get: { pendingRestoreURL != nil },
                set: { if !$0 { pendingRestoreURL = nil } }
            ), titleVisibility: .visible) {
                Button("Mevcut verilerin yerine yükle", role: .destructive) { restore() }
            } message: {
                Text("Şu anki tüm kayıtların silinip yedekteki verilerle değiştirilecek.")
            }
            .confirmationDialog("Tüm veriler silinsin mi?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button("Her şeyi sil", role: .destructive, action: deleteAll)
            } message: {
                Text("Kayıtlar, kategoriler, sabit ödemeler, varlıklar ve meydan okumalar kalıcı olarak silinir. Önce yedek almanı öneririm.")
            }
            .alert("Kese", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    // MARK: Sections

    private var appearanceSection: some View {
        Section("Görünüm") {
            Picker("Tema", selection: $appearance) {
                Text("Sistem").tag("system")
                Text("Açık").tag("light")
                Text("Koyu").tag("dark")
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            NavigationLink(value: SettingsRoute.currency) {
                MenuRow(icon: "banknote.fill", title: "Para birimi", trailing: currency)
            }

            if store.isPro {
                NavigationLink(value: SettingsRoute.accent) {
                    MenuRow(icon: "paintpalette.fill", title: "Vurgu rengi", subtitle: "Uygulamanın ana rengi")
                }
            } else {
                Button { router.showPaywall(.pro) } label: {
                    MenuRow(icon: "paintpalette.fill", title: "Vurgu rengi", subtitle: "Uygulamanın ana rengi", pro: true)
                }
            }
        }
    }

    private var managementSection: some View {
        Section("Yönetim") {
            NavigationLink(value: SettingsRoute.categories) {
                MenuRow(icon: "tag.fill", title: "Kategoriler", trailing: "\(categories.count)", iconColor: .gray)
            }
            NavigationLink(value: SettingsRoute.budgets) {
                MenuRow(icon: "target", title: "Bütçeler", trailing: monthlyBudget > 0 ? Money.format(monthlyBudget) : "Yok", iconColor: .gray)
            }
            NavigationLink(value: SettingsRoute.recurring) {
                MenuRow(icon: "arrow.triangle.2.circlepath", title: "Sabit ödemeler ve gelirler", subtitle: "Kira, fatura, abonelik, maaş", iconColor: .gray)
            }
            proLink(.installments, icon: "creditcard.fill", title: "Taksitler", subtitle: "Kalan taksitler ve önümüzdeki aylar")
            NavigationLink(value: SettingsRoute.challenges) {
                MenuRow(icon: "flag.checkered", title: "Meydan okumalar", subtitle: "Tasarruf hedefleri ve rozetler", iconColor: .gray)
            }
            proLink(.yearlyReport, icon: "chart.bar.fill", title: "Yıllık rapor", subtitle: "Ay ay gelir, gider ve birikim")
        }
    }

    @ViewBuilder
    private func proLink(_ route: SettingsRoute, icon: String, title: String, subtitle: String) -> some View {
        if store.isPro {
            NavigationLink(value: route) {
                MenuRow(icon: icon, title: title, subtitle: subtitle, iconColor: .gray)
            }
        } else {
            Button { router.showPaywall(.pro) } label: {
                MenuRow(icon: icon, title: title, subtitle: subtitle, pro: true, iconColor: .gray)
            }
        }
    }

    private var notificationSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { notificationsEnabled },
                set: { newValue in
                    if newValue {
                        Task {
                            let granted = await NotificationService.shared.requestAuthorization()
                            notificationsEnabled = granted
                            if !granted { alertMessage = "Bildirim izni verilmedi. iPhone Ayarlar → Kese → Bildirimler'den açabilirsin." }
                            NotificationService.shared.reschedule()
                        }
                    } else {
                        notificationsEnabled = false
                        NotificationService.shared.reschedule()
                    }
                }
            )) {
                settingLabel("Bildirimler", "Bütçe %80 ve aşım uyarıları")
            }

            Toggle(isOn: $eveningReminder) {
                settingLabel("Akşam hatırlatıcısı", notificationsEnabled ? "Her gün harcamalarını eklemeyi hatırlatır" : "Önce bildirimleri aç")
            }
            .disabled(!notificationsEnabled)

            if eveningReminder && notificationsEnabled {
                DatePicker("Saat", selection: eveningTime, displayedComponents: .hourAndMinute)
            }

            Toggle(isOn: $weeklySummary) {
                settingLabel("Haftalık özet", notificationsEnabled ? "Pazar akşamları" : "Önce bildirimleri aç")
            }
            .disabled(!notificationsEnabled)

            if store.isPro {
                Toggle(isOn: $monthlyReport) {
                    settingLabel("Ay sonu raporu", "Her ayın 1'inde hatırlatma")
                }
                .disabled(!notificationsEnabled)
            } else {
                Button { router.showPaywall(.pro) } label: {
                    HStack {
                        settingLabel("Ay sonu raporu", "Kese Pro")
                        Spacer()
                        ProBadge()
                    }
                }
                .buttonStyle(.plain)
            }

            Toggle(isOn: $faceIDEnabled) {
                settingLabel("\(BiometricLock.biometryName) ile kilitle", "Açılışta ve 1 dakikadan uzun aradan sonra sorar")
            }
        } header: {
            Text("Bildirim ve güvenlik")
        }
        .onChange(of: eveningReminder) { _, _ in NotificationService.shared.reschedule() }
        .onChange(of: eveningMinutes) { _, _ in NotificationService.shared.reschedule() }
        .onChange(of: weeklySummary) { _, _ in NotificationService.shared.reschedule() }
        .onChange(of: monthlyReport) { _, _ in NotificationService.shared.reschedule() }
    }

    private var eveningTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: eveningMinutes / 60, minute: eveningMinutes % 60, second: 0, of: .now) ?? .now
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                eveningMinutes = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private var backupSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                if lastBackup > 0 {
                    Text("Son yedek: \(DateText.full(Date(timeIntervalSince1970: lastBackup)))")
                        .font(.subheadline.weight(.semibold))
                } else {
                    Text("Henüz yedek alınmadı")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                Text("Telefon değişirse ya da uygulama silinirse veriler kaybolabilir. Ayda bir yedek alıp Dosyalar'a veya iCloud Drive'a kaydetmeni öneririm.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

            Button { export { try BackupService.makeBackup(context: context) } } label: {
                Label("Yedek al", systemImage: "externaldrive.fill.badge.plus")
            }
            Button { export { try BackupService.makeCSV(context: context) } } label: {
                Label("Excel'e aktar (CSV)", systemImage: "tablecells")
            }
            Button { showImporter = true } label: {
                Label("Yedekten geri yükle", systemImage: "arrow.counterclockwise")
            }
        } header: {
            Text("Yedekleme")
        }
    }

    #if DEBUG
    private var developerSection: some View {
        Section {
            Toggle("Pro + Premium'u aç (test)", isOn: Binding(
                get: { store.debugUnlock },
                set: { store.debugUnlock = $0 }
            ))
            Button("Örnek veri ekle") {
                SampleData.insert(into: context)
                try? context.save()
                alertMessage = "Son 80 güne örnek kayıtlar eklendi."
            }
        } header: {
            Text("Geliştirici")
        } footer: {
            Text("Bu bölüm yalnızca Debug derlemesinde görünür; App Store sürümünde yoktur.")
        }
    }
    #endif

    private func settingLabel(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Actions

    private func export(_ make: () throws -> URL) {
        do {
            shareItem = ShareItem(url: try make())
        } catch {
            alertMessage = "Dışa aktarma başarısız: \(error.localizedDescription)"
        }
    }

    private func restore() {
        guard let url = pendingRestoreURL else { return }
        pendingRestoreURL = nil
        do {
            let count = try BackupService.restore(from: url, context: context)
            alertMessage = "Yedek yüklendi: \(count) kayıt."
            NotificationService.shared.reschedule()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func deleteAll() {
        Persistence.deleteEverything(context)
        Persistence.insertDefaultCategories(into: context)
        try? context.save()
        alertMessage = "Tüm veriler silindi."
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

// MARK: - Small pickers

struct CurrencyPickerView: View {
    @AppStorage(SettingsKey.currency) private var currency = "TRY"

    var body: some View {
        List {
            Section {
                ForEach(Money.supportedCurrencies, id: \.code) { item in
                    Button {
                        currency = item.code
                    } label: {
                        HStack {
                            Text(item.code).font(.body.weight(.semibold)).frame(width: 50, alignment: .leading)
                            Text(item.name)
                            Spacer()
                            if currency == item.code {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Para birimi yalnızca gösterimi değiştirir; mevcut tutarlar çevrilmez.")
            }
        }
        .navigationTitle("Para birimi")
    }
}

struct AccentPickerView: View {
    @AppStorage(SettingsKey.accentHex) private var accentHex = Theme.defaultAccentHex

    var body: some View {
        List {
            ForEach(Theme.accentOptions, id: \.hex) { option in
                Button {
                    accentHex = option.hex
                } label: {
                    HStack(spacing: 14) {
                        Circle().fill(Color(hex: option.hex)).frame(width: 28, height: 28)
                        Text(option.name)
                        Spacer()
                        if accentHex == option.hex {
                            Image(systemName: "checkmark").foregroundStyle(Color(hex: option.hex))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle("Vurgu rengi")
    }
}
