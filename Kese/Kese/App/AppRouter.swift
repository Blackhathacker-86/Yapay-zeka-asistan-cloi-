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
    /// Category to preselect, e.g. from a widget button.
    var categoryName: String?
}

/// App-wide navigation state. Shared with App Intents so Siri / Back Tap can open the add sheet.
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var tab: AppTab = .summary
    var addRequest: AddRequest?
    var paywall: PaywallTier?

    func openAdd(kind: EntryKind = .expense, prefill: String? = nil, categoryName: String? = nil) {
        addRequest = AddRequest(kind: kind, editing: nil, prefill: prefill, categoryName: categoryName)
    }

    /// Handles kese://add, kese://add?category=Market, kese://add?kind=income, kese://summary, kese://history
    func handle(_ url: URL) {
        guard url.scheme == DeepLink.scheme else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }

        switch url.host {
        case "add":
            paywall = nil
            tab = .summary
            openAdd(kind: value("kind") == "income" ? .income : .expense, categoryName: value("category"))
        case "history":
            addRequest = nil
            tab = .history
        default:
            addRequest = nil
            tab = .summary
        }
    }

    func edit(_ record: Record) {
        addRequest = AddRequest(kind: record.kind, editing: record, prefill: nil, categoryName: nil)
    }

    func showPaywall(_ tier: PaywallTier = .pro) {
        paywall = tier
    }
}
