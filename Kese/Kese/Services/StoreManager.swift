import Foundation
import Observation
import StoreKit

/// StoreKit 2 purchases. Pro unlocks the spending features, Premium adds the portfolio.
/// Product ids must match App Store Connect (and Kese.storekit for local testing).
@MainActor
@Observable
final class StoreManager {
    static let shared = StoreManager()

    enum ProductID {
        static let proYearly = "kese.pro.yearly"
        static let proMonthly = "kese.pro.monthly"
        static let proLifetime = "kese.pro.lifetime"
        static let premiumYearly = "kese.premium.yearly"
        static let premiumMonthly = "kese.premium.monthly"

        static let pro: Set<String> = [proYearly, proMonthly, proLifetime]
        static let premium: Set<String> = [premiumYearly, premiumMonthly]
        static let all: [String] = [proYearly, proMonthly, proLifetime, premiumYearly, premiumMonthly]
    }

    private(set) var products: [Product] = []
    private(set) var purchasedIDs: Set<String> = []
    var isPurchasing = false
    var errorMessage: String?

    /// Debug-only switch to try every feature without buying (Ayarlar → Geliştirici).
    var debugUnlock: Bool = UserDefaults.standard.bool(forKey: SettingsKey.debugUnlock) {
        didSet { UserDefaults.standard.set(debugUnlock, forKey: SettingsKey.debugUnlock) }
    }

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    var isPremium: Bool {
        debugUnlockActive || !purchasedIDs.isDisjoint(with: ProductID.premium)
    }

    var isPro: Bool {
        isPremium || !purchasedIDs.isDisjoint(with: ProductID.pro)
    }

    private var debugUnlockActive: Bool {
        #if DEBUG
        return debugUnlock
        #else
        return false
        #endif
    }

    init() {
        updatesTask = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    func product(_ id: String) -> Product? {
        products.first { $0.id == id }
    }

    func loadProducts() async {
        guard products.isEmpty else { return }
        do {
            products = try await Product.products(for: ProductID.all)
        } catch {
            errorMessage = "Ürünler yüklenemedi: \(error.localizedDescription)"
        }
    }

    func refreshEntitlements() async {
        var ids = Set<String>()
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil {
                ids.insert(transaction.productID)
            }
        }
        purchasedIDs = ids
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    errorMessage = "Satın alma doğrulanamadı."
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return true
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = "Geri yükleme başarısız: \(error.localizedDescription)"
        }
        await refreshEntitlements()
    }
}
