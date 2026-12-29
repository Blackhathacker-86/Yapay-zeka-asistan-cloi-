import Combine
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.faceIDEnabled) private var faceIDEnabled = false
    @State private var lock = BiometricLock()
    @State private var didBootstrap = false
    /// A widget link that arrived while the app was locked; opened after unlock.
    @State private var pendingURL: URL?

    var body: some View {
        @Bindable var router = router

        ZStack {
            TabView(selection: $router.tab) {
                SummaryView()
                    .tabItem { Label("Özet", systemImage: "chart.pie.fill") }
                    .tag(AppTab.summary)
                HistoryView()
                    .tabItem { Label("Geçmiş", systemImage: "list.bullet.rectangle.fill") }
                    .tag(AppTab.history)
                PortfolioView()
                    .tabItem { Label("Portföy", systemImage: "chart.line.uptrend.xyaxis") }
                    .tag(AppTab.portfolio)
                SettingsView()
                    .tabItem { Label("Ayarlar", systemImage: "gearshape.fill") }
                    .tag(AppTab.settings)
            }

            if faceIDEnabled && lock.isLocked {
                LockView(lock: lock)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .sheet(item: $router.addRequest) { request in
            AddEntryView(request: request)
        }
        .sheet(item: $router.paywall) { tier in
            PaywallView(initialTier: tier)
        }
        .task {
            guard !didBootstrap else { return }
            didBootstrap = true
            Persistence.seedIfNeeded(context)
            RecurringEngine.run(context: context)
            NotificationService.shared.configure()
            NotificationService.shared.reschedule()
            if faceIDEnabled { lock.authenticate() } else { lock.isLocked = false }
            WidgetSync.refresh(context: context)
        }
        .onOpenURL { url in
            if faceIDEnabled && lock.isLocked {
                pendingURL = url
            } else {
                router.handle(url)
            }
        }
        .onChange(of: lock.isLocked) { _, locked in
            guard !locked, let url = pendingURL else { return }
            pendingURL = nil
            router.handle(url)
        }
        // Every save (sheet, swipe-delete, restore, Siri) refreshes the widget snapshot.
        .onReceive(
            NotificationCenter.default.publisher(for: ModelContext.didSave)
                .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
        ) { _ in
            WidgetSync.refresh(context: context)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                lock.didEnterBackground()
                WidgetSync.refresh(context: context)
            case .active:
                lock.didBecomeActive(lockEnabled: faceIDEnabled)
                if faceIDEnabled && lock.isLocked { lock.authenticate() }
                if RecurringEngine.run(context: context) > 0 {
                    WidgetSync.refresh(context: context)
                }
            default:
                break
            }
        }
    }
}

struct LockView: View {
    let lock: BiometricLock

    var body: some View {
        ZStack {
            Color.pageBackground.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: BiometricLock.biometryIcon)
                    .font(.system(size: 54, weight: .light))
                    .foregroundStyle(.tint)
                Text("Kese kilitli")
                    .font(.title2.bold())
                Text("Devam etmek için \(BiometricLock.biometryName) kullan.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Kilidi aç") { lock.authenticate() }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 260)
                    .padding(.top, 8)
            }
            .padding(32)
        }
    }
}

#Preview {
    RootView()
        .environment(AppRouter.shared)
        .environment(StoreManager.shared)
        .modelContainer(Persistence.preview)
}
