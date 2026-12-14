import Foundation

/// Live prices for portfolio assets.
/// - Crypto: CoinGecko public API (no key needed).
/// - Currencies and gold: open.er-api.com (no key needed). Gold uses XAU when the feed provides it.
/// Other asset types (funds, stocks, deposits, real estate) are updated by hand.
enum PriceService {
    private static let troyOunceInGrams = 31.1034768

    struct ERResponse: Decodable {
        let result: String?
        let rates: [String: Double]
    }

    static func cryptoPrices(ids: [String], currency: String) async throws -> [String: Double] {
        let cleanIDs = ids.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !cleanIDs.isEmpty else { return [:] }
        var components = URLComponents(string: "https://api.coingecko.com/api/v3/simple/price")!
        components.queryItems = [
            URLQueryItem(name: "ids", value: cleanIDs.joined(separator: ",")),
            URLQueryItem(name: "vs_currencies", value: currency.lowercased())
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let decoded = try JSONDecoder().decode([String: [String: Double]].self, from: data)
        return decoded.compactMapValues { $0[currency.lowercased()] }
    }

    /// Rates where 1 `base` = rate × code.
    static func exchangeRates(base: String) async throws -> [String: Double] {
        let url = URL(string: "https://open.er-api.com/v6/latest/\(base.uppercased())")!
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(ERResponse.self, from: data).rates
    }

    /// Updates `currentPrice` of every asset that has a price source. Returns how many were updated.
    @MainActor
    static func refresh(_ assets: [Asset], currency: String) async -> Int {
        var updated = 0

        let cryptoAssets = assets.filter { $0.type == .crypto && !$0.priceSourceID.isEmpty }
        if !cryptoAssets.isEmpty,
           let prices = try? await cryptoPrices(ids: cryptoAssets.map(\.priceSourceID), currency: currency) {
            for asset in cryptoAssets {
                if let price = prices[asset.priceSourceID.lowercased().trimmingCharacters(in: .whitespaces)] {
                    asset.currentPrice = price
                    asset.updatedAt = .now
                    updated += 1
                }
            }
        }

        let fxAssets = assets.filter { ($0.type == .currency || $0.type == .gold) && !$0.priceSourceID.isEmpty }
        if !fxAssets.isEmpty, let rates = try? await exchangeRates(base: currency) {
            for asset in fxAssets {
                let source = asset.priceSourceID.uppercased().trimmingCharacters(in: .whitespaces)
                var price: Double?
                if asset.type == .gold {
                    if let xau = rates["XAU"], xau > 0 {
                        let ounce = 1 / xau
                        price = (source == "ONS" || source == "XAU") ? ounce : ounce / troyOunceInGrams
                    }
                } else if let rate = rates[source], rate > 0 {
                    price = 1 / rate
                }
                if let price {
                    asset.currentPrice = price
                    asset.updatedAt = .now
                    updated += 1
                }
            }
        }

        return updated
    }
}
