import Charts
import SwiftData
import SwiftUI

struct PortfolioView: View {
    @Environment(StoreManager.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if store.isPremium {
                    PortfolioContentView()
                } else {
                    PortfolioTeaserView()
                }
            }
            .navigationTitle("Portföy")
        }
    }
}

// MARK: - Locked state

struct PortfolioTeaserView: View {
    @Environment(AppRouter.self) private var router

    private let features: [(icon: String, text: String)] = [
        ("chart.line.uptrend.xyaxis", "Tüm varlıklarının toplam değeri tek ekranda"),
        ("square.grid.3x3.fill", "Kripto, döviz, altın, fon, hisse, mevduat, gayrimenkul"),
        ("plusminus.circle.fill", "Ortalama maliyet ve kâr / zarar"),
        ("arrow.clockwise.circle.fill", "Kripto, döviz ve altında canlı fiyat"),
        ("chart.pie.fill", "Varlık dağılımı grafiği")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color.indigo.opacity(0.2))
                    .frame(width: 84, height: 84)
                    .overlay(
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.indigo)
                    )
                Text("Harcamaların ve yatırımların tek yerde")
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(features, id: \.text) { feature in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: feature.icon)
                                .foregroundStyle(.tint)
                                .frame(width: 24)
                            Text(feature.text)
                        }
                    }
                }
                Button {
                    router.showPaywall(.premium)
                } label: {
                    Label("Kese Premium'u incele", systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .card(padding: 24)
            .padding(20)
        }
        .background(Color.pageBackground)
    }
}

// MARK: - Portfolio

struct PortfolioContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Asset.createdAt) private var assets: [Asset]
    @State private var editing: AssetEditRequest?
    @State private var isRefreshing = false
    @State private var refreshMessage: String?

    private var totalValue: Double { assets.reduce(0) { $0 + $1.totalValue } }
    private var totalCost: Double { assets.reduce(0) { $0 + $1.totalCost } }
    private var profit: Double { totalValue - totalCost }

    private var allocation: [(type: AssetType, value: Double)] {
        Dictionary(grouping: assets, by: \.type)
            .map { (type: $0.key, value: $0.value.reduce(0) { $0 + $1.totalValue }) }
            .filter { $0.value > 0 }
            .sorted { $0.value > $1.value }
    }

    var body: some View {
        List {
            Section {
                summaryCard
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            if assets.isEmpty {
                EmptyStateView(icon: "chart.pie", title: "Henüz varlık yok", message: "Sağ üstteki + ile ilk varlığını ekle: ör. 0,05 BTC, 100 USD, 10 gram altın.")
                    .listRowBackground(Color.clear)
            }

            ForEach(AssetType.allCases) { type in
                let items = assets.filter { $0.type == type }
                if !items.isEmpty {
                    Section(type.title) {
                        ForEach(items) { asset in
                            Button { editing = AssetEditRequest(asset: asset) } label: {
                                AssetRow(asset: asset)
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button(role: .destructive) {
                                    context.delete(asset)
                                    try? context.save()
                                } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }

            if let refreshMessage {
                Text(refreshMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.pageBackground)
        .refreshable { await refreshPrices() }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    Task { await refreshPrices() }
                } label: {
                    if isRefreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(isRefreshing || assets.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = AssetEditRequest(asset: nil) } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editing) { request in
            AssetEditView(asset: request.asset)
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("Toplam değer")
            Text(Money.format(totalValue.rounded()))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
            if totalCost > 0 {
                HStack(spacing: 6) {
                    Image(systemName: profit >= 0 ? "arrow.up.right" : "arrow.down.right")
                    Text("\(Money.signed(profit.rounded())) (\(Money.percent(profit / totalCost)))")
                    Text("toplam kâr / zarar").foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(profit >= 0 ? Theme.positive : Theme.negative)
            }

            if allocation.count > 1 {
                HStack(spacing: 16) {
                    Chart(allocation, id: \.type) { item in
                        SectorMark(angle: .value("Değer", item.value), innerRadius: .ratio(0.6), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(item.type.color)
                    }
                    .chartLegend(.hidden)
                    .frame(width: 110, height: 110)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(allocation, id: \.type) { item in
                            HStack(spacing: 8) {
                                Circle().fill(item.type.color).frame(width: 9, height: 9)
                                Text(item.type.title).font(.footnote)
                                Spacer()
                                Text(Money.percent(totalValue > 0 ? item.value / totalValue : 0))
                                    .font(.footnote.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .card(padding: 20)
    }

    private func refreshPrices() async {
        isRefreshing = true
        let count = await PriceService.refresh(assets, currency: Money.currencyCode)
        try? context.save()
        isRefreshing = false
        refreshMessage = count > 0
            ? "\(count) varlığın fiyatı güncellendi · \(DateText.time(.now))"
            : "Güncellenecek otomatik fiyatlı varlık bulunamadı. Kripto için CoinGecko kimliği, döviz için kod gir."
    }
}

struct AssetEditRequest: Identifiable {
    let id = UUID()
    let asset: Asset?
}

struct AssetRow: View {
    let asset: Asset

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(icon: asset.type.icon, color: asset.type.color)
            VStack(alignment: .leading, spacing: 3) {
                Text(asset.name).font(.body.weight(.medium))
                Text("\(asset.quantity.formatted(.number.locale(Money.locale).precision(.fractionLength(0...6)))) × \(Money.precise(asset.currentPrice))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(Money.format(asset.totalValue.rounded()))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                if asset.totalCost > 0 {
                    Text("\(Money.signed(asset.profit.rounded())) · \(Money.percent(asset.profitRatio))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(asset.profit >= 0 ? Theme.positive : Theme.negative)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Add / edit asset

struct AssetEditView: View {
    let asset: Asset?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var type: AssetType
    @State private var quantityText: String
    @State private var costText: String
    @State private var priceText: String
    @State private var sourceID: String
    @State private var note: String
    @State private var isFetching = false
    @State private var fetchError: String?

    init(asset: Asset?) {
        self.asset = asset
        _name = State(initialValue: asset?.name ?? "")
        _type = State(initialValue: asset?.type ?? .crypto)
        _quantityText = State(initialValue: asset.map { Money.inputString($0.quantity) } ?? "")
        _costText = State(initialValue: asset.map { Money.inputString($0.averageCost) } ?? "")
        _priceText = State(initialValue: asset.map { Money.inputString($0.currentPrice) } ?? "")
        _sourceID = State(initialValue: asset?.priceSourceID ?? "")
        _note = State(initialValue: asset?.note ?? "")
    }

    private var quantity: Double { QuickParser.parseNumber(quantityText) ?? 0 }
    private var cost: Double { QuickParser.parseNumber(costText) ?? 0 }
    private var price: Double { QuickParser.parseNumber(priceText) ?? 0 }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && quantity > 0 }
    private var supportsLivePrice: Bool { type == .crypto || type == .currency || type == .gold }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Varlık sınıfı", selection: $type) {
                        ForEach(AssetType.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                    }
                    TextField("Ad (ör. Bitcoin, Gram altın)", text: $name)
                }

                Section("Miktar ve maliyet") {
                    LabeledContent("Miktar") {
                        TextField("0", text: $quantityText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Ortalama birim maliyet") {
                        TextField(Money.symbol, text: $costText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Güncel birim fiyat") {
                        TextField(Money.symbol, text: $priceText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                }

                if supportsLivePrice {
                    Section {
                        TextField("Fiyat kaynağı", text: $sourceID)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            Task { await fetchPrice() }
                        } label: {
                            HStack {
                                Text("Güncel fiyatı çek")
                                if isFetching { Spacer(); ProgressView() }
                            }
                        }
                        .disabled(sourceID.trimmingCharacters(in: .whitespaces).isEmpty || isFetching)
                    } header: {
                        Text("Canlı fiyat")
                    } footer: {
                        Text(fetchError ?? type.sourceHint ?? "")
                    }
                }

                if quantity > 0 && price > 0 {
                    Section {
                        LabeledContent("Toplam değer", value: Money.format(quantity * price))
                        if cost > 0 {
                            LabeledContent("Kâr / zarar", value: Money.signed(quantity * (price - cost)))
                        }
                    }
                }

                Section("Not") {
                    TextField("İsteğe bağlı", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(asset == nil ? "Varlık ekle" : "Varlığı düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: save).disabled(!canSave)
                }
            }
        }
    }

    private func fetchPrice() async {
        isFetching = true
        fetchError = nil
        let probe = Asset(name: name, type: type, quantity: 1, averageCost: 0, currentPrice: 0, priceSourceID: sourceID)
        let updated = await PriceService.refresh([probe], currency: Money.currencyCode)
        isFetching = false
        if updated > 0 {
            priceText = Money.inputString((probe.currentPrice * 100).rounded() / 100)
            if cost == 0 { costText = priceText }
        } else {
            fetchError = "Fiyat bulunamadı. Kaynağı kontrol et ya da fiyatı elle gir."
        }
    }

    private func save() {
        let finalPrice = price > 0 ? price : cost
        if let asset {
            asset.name = name.trimmingCharacters(in: .whitespaces)
            asset.type = type
            asset.quantity = quantity
            asset.averageCost = cost
            asset.currentPrice = finalPrice
            asset.priceSourceID = sourceID.trimmingCharacters(in: .whitespaces)
            asset.note = note
            asset.updatedAt = .now
        } else {
            context.insert(Asset(
                name: name.trimmingCharacters(in: .whitespaces),
                type: type,
                quantity: quantity,
                averageCost: cost,
                currentPrice: finalPrice,
                priceSourceID: sourceID.trimmingCharacters(in: .whitespaces),
                note: note
            ))
        }
        try? context.save()
        dismiss()
    }
}
