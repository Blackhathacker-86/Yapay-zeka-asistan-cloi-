import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(StoreManager.self) private var store

    @State private var tier: PaywallTier
    @State private var selectedID: String
    @State private var showAllFeatures = false
    @State private var redeemOffer = false
    @State private var message: String?

    init(initialTier: PaywallTier) {
        _tier = State(initialValue: initialTier)
        _selectedID = State(initialValue: initialTier == .pro ? StoreManager.ProductID.proYearly : StoreManager.ProductID.premiumYearly)
    }

    // MARK: Content

    private struct Feature: Identifiable {
        let icon: String
        let title: String
        let detail: String
        var id: String { title }
    }

    private struct Plan: Identifiable {
        let id: String
        let title: String
        let fallbackPrice: String
        let note: String?
    }

    private let proFeatures: [Feature] = [
        Feature(icon: "creditcard.fill", title: "Taksit takibi", detail: "Kalan taksitler ve önümüzdeki ayların yükü"),
        Feature(icon: "target", title: "Kategori bütçeleri", detail: "Her kategoriye ayrı sınır ve %80 / aşım uyarısı"),
        Feature(icon: "arrow.triangle.2.circlepath", title: "Sınırsız sabit ödeme", detail: "Kira, fatura, abonelik: istediğin kadar, otomatik"),
        Feature(icon: "clock.arrow.circlepath", title: "Tüm geçmiş", detail: "İki aydan eski kayıtlar ve arama"),
        Feature(icon: "sparkles", title: "Akıllı öngörüler", detail: "“Bu hafta yemek normalin %45 üstünde” gibi uyarılar"),
        Feature(icon: "chart.bar.fill", title: "Yıllık rapor", detail: "Ay ay gelir, gider, birikim oranı"),
        Feature(icon: "banknote.fill", title: "Ödeme yöntemleri", detail: "Nakit, kredi kartı, banka kartı, havale"),
        Feature(icon: "bell.badge.fill", title: "Ay sonu raporu", detail: "Her ayın başında hatırlatma"),
        Feature(icon: "paintpalette.fill", title: "Vurgu rengi", detail: "Uygulamayı kendi rengine boya")
    ]

    private let premiumFeatures: [Feature] = [
        Feature(icon: "checkmark.seal.fill", title: "Pro'nun tüm özellikleri", detail: "Harcama tarafındaki her şey dahil"),
        Feature(icon: "chart.line.uptrend.xyaxis", title: "Portföy takibi", detail: "Tüm varlıklarının toplam değeri tek ekranda"),
        Feature(icon: "square.grid.3x3.fill", title: "8 varlık sınıfı", detail: "Kripto, döviz, altın, fon, hisse, mevduat, gayrimenkul"),
        Feature(icon: "arrow.clockwise.circle.fill", title: "Canlı fiyat", detail: "Kripto, döviz ve gram altın fiyatı tek dokunuşla"),
        Feature(icon: "plusminus.circle.fill", title: "Kâr / zarar", detail: "Ortalama maliyete göre varlık ve portföy bazında"),
        Feature(icon: "chart.pie.fill", title: "Dağılım grafiği", detail: "Paranın hangi varlıklarda durduğunu gör")
    ]

    private var features: [Feature] { tier == .pro ? proFeatures : premiumFeatures }

    private var plans: [Plan] {
        switch tier {
        case .pro:
            return [
                Plan(id: StoreManager.ProductID.proYearly, title: "Yıllık", fallbackPrice: "₺499,99", note: "1 hafta ücretsiz"),
                Plan(id: StoreManager.ProductID.proMonthly, title: "Aylık", fallbackPrice: "₺69,99", note: nil),
                Plan(id: StoreManager.ProductID.proLifetime, title: "Ömür boyu", fallbackPrice: "₺899,99", note: "Tek seferlik ödeme")
            ]
        case .premium:
            return [
                Plan(id: StoreManager.ProductID.premiumYearly, title: "Yıllık", fallbackPrice: "₺999,99", note: "1 hafta ücretsiz"),
                Plan(id: StoreManager.ProductID.premiumMonthly, title: "Aylık", fallbackPrice: "₺129,99", note: nil)
            ]
        }
    }

    private var alreadyOwned: Bool { tier == .pro ? store.isPro : store.isPremium }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Picker("Plan", selection: $tier.animation(.snappy)) {
                        Text("Pro").tag(PaywallTier.pro)
                        Text("Premium").tag(PaywallTier.premium)
                    }
                    .pickerStyle(.segmented)

                    header
                    featureCard

                    if alreadyOwned {
                        Label("Bu plan sende zaten açık. Teşekkürler!", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(.tint)
                            .padding(.vertical, 12)
                    } else {
                        VStack(spacing: 12) {
                            ForEach(plans) { plan in planRow(plan) }
                        }
                        Button(action: purchase) {
                            if store.isPurchasing {
                                ProgressView().tint(.black)
                            } else {
                                Text(callToAction)
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(store.isPurchasing)
                    }

                    links
                    legal
                }
                .padding(20)
            }
            .background(Color.pageBackground)
            .navigationTitle(tier == .pro ? "Kese Pro" : "Kese Premium")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onChange(of: tier) { _, newTier in
                selectedID = newTier == .pro ? StoreManager.ProductID.proYearly : StoreManager.ProductID.premiumYearly
            }
            .offerCodeRedemption(isPresented: $redeemOffer) { _ in
                Task { await store.refreshEntitlements() }
            }
            .alert("Kese", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
            .task { await store.loadProducts() }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(.tint.opacity(0.15)).frame(width: 96, height: 96)
                Circle().strokeBorder(.tint.opacity(0.4), lineWidth: 2).frame(width: 96, height: 96)
                Image(systemName: tier == .pro ? "turkishlirasign" : "chart.line.uptrend.xyaxis")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(.tint)
            }
            Text(tier == .pro ? "Kese Pro" : "Kese Premium")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
            Text(tier == .pro ? "Paranın nereye gittiğini tam olarak gör." : "Harcamaların ve yatırımların tek uygulamada.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var featureCard: some View {
        let visible = showAllFeatures ? features : Array(features.prefix(6))
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(visible) { feature in
                HStack(alignment: .top, spacing: 14) {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(.tint.opacity(0.15))
                        .frame(width: 38, height: 38)
                        .overlay(Image(systemName: feature.icon).foregroundStyle(.tint))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(feature.title).font(.body.weight(.semibold))
                        Text(feature.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if features.count > 6 {
                Button(showAllFeatures ? "Daha az göster" : "Tümünü gör (\(features.count))") {
                    withAnimation(.snappy) { showAllFeatures.toggle() }
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
            }
        }
        .card(padding: 20)
    }

    private func planRow(_ plan: Plan) -> some View {
        let product = store.product(plan.id)
        let isSelected = selectedID == plan.id
        return Button {
            selectedID = plan.id
        } label: {
            HStack(spacing: 14) {
                Group {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                    } else {
                        Image(systemName: "circle").foregroundStyle(.secondary)
                    }
                }
                .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.headline)
                    if let detail = detail(for: plan, product: product) {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(product?.displayPrice ?? plan.fallbackPrice)
                    .font(.headline)
                    .monospacedDigit()
            }
            .padding(18)
            .background {
                if isSelected {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.tint.opacity(0.1))
                        RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.tint, lineWidth: 2)
                    }
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.cardBackground)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func detail(for plan: Plan, product: Product?) -> String? {
        var parts: [String] = []
        if let note = plan.note { parts.append(note) }
        if let product, product.subscription?.subscriptionPeriod.unit == .year {
            let monthly = product.price / 12
            parts.append("aylık \(monthly.formatted(product.priceFormatStyle.precision(.fractionLength(2))))")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var callToAction: String {
        let plan = plans.first { $0.id == selectedID }
        let price = store.product(selectedID)?.displayPrice ?? plan?.fallbackPrice ?? ""
        if let product = store.product(selectedID), product.subscription?.introductoryOffer != nil {
            return "1 hafta ücretsiz, sonra \(price)"
        }
        if selectedID == StoreManager.ProductID.proLifetime { return "\(price) · tek seferlik" }
        return "Devam et · \(price)"
    }

    private var links: some View {
        VStack(spacing: 14) {
            HStack(spacing: 24) {
                Button("Satın alımları geri yükle") {
                    Task {
                        await store.restore()
                        message = store.isPro ? "Satın alımların geri yüklendi." : "Geri yüklenecek satın alım bulunamadı."
                    }
                }
                Button("Teklif kodu kullan") { redeemOffer = true }
            }
            .font(.subheadline.weight(.semibold))
        }
    }

    private var legal: some View {
        VStack(spacing: 12) {
            Text("Abonelik, dönem bitmeden en az 24 saat önce iptal edilmezse aynı ücretle otomatik yenilenir. Ödeme Apple Kimliği hesabından alınır. Aboneliğini App Store hesap ayarlarından yönetebilir veya iptal edebilirsin. Ömür boyu plan tek seferlik ödemedir.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 24) {
                Button("Kullanım Koşulları") { open(LegalLinks.terms) }
                Button("Gizlilik Politikası") { open(LegalLinks.privacy) }
            }
            .font(.caption.weight(.semibold))
        }
    }

    // MARK: Actions

    private func open(_ string: String) {
        if let url = URL(string: string) { openURL(url) }
    }

    private func purchase() {
        guard let product = store.product(selectedID) else {
            message = "Ürünler App Store'dan yüklenemedi. Xcode'da test için şemaya Kese.storekit dosyasını seç (README'de anlatılıyor) ya da App Store Connect'te ürünleri oluştur."
            return
        }
        Task {
            let success = await store.purchase(product)
            if success { dismiss() } else if let error = store.errorMessage {
                message = error
                store.errorMessage = nil
            }
        }
    }
}

enum LegalLinks {
    /// Apple's standard EULA. Replace with your own terms if you have them.
    static let terms = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
    /// TODO: Publish your own privacy policy and put its address here (required by the App Store).
    static let privacy = "https://example.com/kese/gizlilik"
}
