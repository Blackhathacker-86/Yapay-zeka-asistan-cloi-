import AppIntents
import SwiftUI
import UIKit

/// The ways to add an expense in a couple of seconds, without opening the app first.
enum QuickSetupStep: String, CaseIterable, Identifiable {
    case siri
    case backTap
    case actionButton
    case homeScreen
    case controlCenter
    case lockScreen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .siri: return "Siri ile söyle"
        case .backTap: return "Arkaya iki kez dokun"
        case .actionButton: return "Eylem Düğmesi"
        case .homeScreen: return "Ana ekrana kısayol"
        case .controlCenter: return "Denetim Merkezi"
        case .lockScreen: return "Kilit ekranı"
        }
    }

    var icon: String {
        switch self {
        case .siri: return "waveform"
        case .backTap: return "hand.tap.fill"
        case .actionButton: return "button.horizontal.top.press.fill"
        case .homeScreen: return "apps.iphone"
        case .controlCenter: return "switch.2"
        case .lockScreen: return "lock.iphone"
        }
    }

    var steps: [String] {
        switch self {
        case .siri:
            return [
                "Ekstra kurulum gerekmez.",
                "“Hey Siri, Kese ile harcama ekle” de.",
                "Siri sorunca “250 market” gibi söyle; harcama kaydedilir."
            ]
        case .backTap:
            return [
                "iPhone Ayarlar → Erişilebilirlik → Dokunma → Arkaya Dokunma.",
                "İki Kez Dokunma'yı seç.",
                "Kestirmeler bölümünden “Hızlı harcama” ya da “Harcama ekranı”nı seç."
            ]
        case .actionButton:
            return [
                "iPhone 15 Pro ve sonrasında: Ayarlar → Eylem Düğmesi.",
                "Kaydırarak “Kestirme”yi seç.",
                "Kese → “Hızlı harcama”yı seç."
            ]
        case .homeScreen:
            return [
                "Kestirmeler uygulamasını aç, Kese'nin kestirmelerini bul.",
                "“Hızlı harcama”ya uzun bas → Ana Ekrana Ekle."
            ]
        case .controlCenter:
            return [
                "iOS 18 ve sonrası: Denetim Merkezi'ni aç, sol üstteki + ile düzenle.",
                "Denetim Ekle → Kestirmeler → Kese “Hızlı harcama”yı ekle."
            ]
        case .lockScreen:
            return [
                "iOS 18 ve sonrası: Kilit ekranına uzun bas → Özelleştir.",
                "Alttaki düğmelerden birine dokun → Kestirmeler → “Hızlı harcama”yı seç."
            ]
        }
    }

    static func doneCount(in stored: String) -> Int {
        let done = Set(stored.split(separator: ",").map(String.init))
        return allCases.filter { done.contains($0.rawValue) }.count
    }
}

struct QuickSetupView: View {
    @AppStorage(SettingsKey.quickSetupDone) private var stored = ""
    @Environment(\.openURL) private var openURL

    private var done: Set<String> {
        Set(stored.split(separator: ",").map(String.init))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Harcamayı yaptığın anda, 3 saniyede kaydet.")
                        .font(.headline)
                    Text("Aşağıdaki yollardan birini ya da birkaçını kur. Kurduğunu “Yaptım” ile işaretle.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    SiriTipView(intent: QuickAddExpenseIntent())
                        .padding(.top, 4)
                }
                .padding(.vertical, 6)
            }

            ForEach(QuickSetupStep.allCases) { step in
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: step.icon)
                                .font(.title3)
                                .foregroundStyle(.tint)
                                .frame(width: 30)
                            Text(step.title).font(.headline)
                            Spacer()
                            Button {
                                toggle(step)
                            } label: {
                                Label(done.contains(step.rawValue) ? "Yapıldı" : "Yaptım",
                                      systemImage: done.contains(step.rawValue) ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.borderless)
                        }
                        ForEach(Array(step.steps.enumerated()), id: \.offset) { index, text in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1).")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20, alignment: .leading)
                                Text(text)
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }

            Section {
                ShortcutsLink()
                    .shortcutsLinkStyle(.automaticOutline)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                Button("iPhone Ayarlar'ını aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
        .navigationTitle("Hızlı ekleme")
    }

    private func toggle(_ step: QuickSetupStep) {
        var current = done
        if current.contains(step.rawValue) {
            current.remove(step.rawValue)
        } else {
            current.insert(step.rawValue)
        }
        stored = current.sorted().joined(separator: ",")
    }
}
