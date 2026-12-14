import Foundation
import Observation

enum AppTab: Hashable {
    case summary, history, portfolio, settings
}

enum PaywallTier: String, Identifiable, CaseIterable {
    case pro, premium
    var id: String { rawValue }
}

/// What the add/edit sheet should show.
struct AddRequest: Identifiable {
    let id = UUID()
    var kind: EntryKind = .expense
    var editing: Record?
    var prefill: String?
}

/// App-wide navigation state. Shared with App Intents so Siri / Back Tap can open the add sheet.
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var tab: AppTab = .summary
    var addRequest: AddRequest?
    var paywall: PaywallTier?

    func openAdd(kind: EntryKind = .expense, prefill: String? = nil) {
        addRequest = AddRequest(kind: kind, editing: nil, prefill: prefill)
    }

    func edit(_ record: Record) {
        addRequest = AddRequest(kind: record.kind, editing: record, prefill: nil)
    }

    func showPaywall(_ tier: PaywallTier = .pro) {
        paywall = tier
    }
}
