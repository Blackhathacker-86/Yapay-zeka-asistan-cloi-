import SwiftUI
import WidgetKit

enum WidgetMoney {
    /// Full amount below 100.000, then "₺125,5 B" / "₺1,2 Mn" so it fits a small widget.
    static func compact(_ value: Double, code: String) -> String {
        let absolute = abs(value)
        guard absolute >= 100_000 else { return Money.format(value.rounded(), code: code) }
        let scaled = absolute >= 1_000_000 ? value / 1_000_000 : value / 1_000
        let suffix = absolute >= 1_000_000 ? " Mn" : " B"
        let number = scaled.formatted(.number.locale(Money.locale).precision(.fractionLength(0...1)))
        return symbol(code) + number + suffix
    }

    /// "Kalan ₺11.550" or, over budget, "Aşım ₺1.200".
    static func leftText(_ left: Double, code: String) -> String {
        left >= 0 ? "Kalan \(compact(left, code: code))" : "Aşım \(compact(-left, code: code))"
    }

    static func symbol(_ code: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Money.locale
        formatter.currencyCode = code
        return formatter.currencySymbol ?? code
    }
}

extension WidgetFamily {
    var isAccessory: Bool {
        switch self {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: return true
        default: return false
        }
    }
}

/// Home Screen widgets get the card colour, Lock Screen widgets stay transparent.
struct KeseWidgetBackground: ViewModifier {
    @Environment(\.widgetFamily) private var family

    func body(content: Content) -> some View {
        content.containerBackground(for: .widget) {
            if family.isAccessory {
                Color.clear
            } else {
                Color("WidgetBackground")
            }
        }
    }
}

extension View {
    func keseWidgetBackground() -> some View { modifier(KeseWidgetBackground()) }
}

/// A thin budget bar: accent until 80 %, orange until 100 %, red after.
struct WidgetBudgetBar: View {
    let ratio: Double
    let accent: Color

    private var color: Color {
        ratio >= 1 ? .red : (ratio >= 0.8 ? .orange : accent)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                Capsule()
                    .fill(color)
                    .frame(width: max(6, proxy.size.width * min(max(ratio, 0), 1)))
                    .widgetAccentable()
            }
        }
        .frame(height: 6)
    }
}

/// Shown until the app writes its first snapshot.
struct WidgetEmptyView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "chart.pie.fill")
                .font(.title2)
                .foregroundStyle(Color("AccentColor"))
                .widgetAccentable()
            Text("Kese'yi bir kez aç")
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Özet burada görünecek.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
