import SwiftData
import SwiftUI

@main
struct KeseApp: App {
    @State private var router = AppRouter.shared
    @State private var store = StoreManager.shared
    @AppStorage(SettingsKey.appearance) private var appearance = "dark"
    @AppStorage(SettingsKey.accentHex) private var accentHex = Theme.defaultAccentHex

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(store)
                .tint(Color(hex: accentHex))
                .preferredColorScheme(colorScheme)
                .task {
                    await store.loadProducts()
                    await store.refreshEntitlements()
                }
        }
        .modelContainer(Persistence.container)
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
