import SwiftUI
import UIKit

enum Theme {
    static let defaultAccentHex = "#5FD39B"
    static let cardRadius: CGFloat = 22
    static let positive = Color(hex: "#5FD39B")
    static let negative = Color(hex: "#FF6B6B")

    static let accentOptions: [(name: String, hex: String)] = [
        ("Nane", "#5FD39B"),
        ("Okyanus", "#4BA3F5"),
        ("Lavanta", "#9D84F7"),
        ("Mercan", "#FF7A66"),
        ("Güneş", "#F5C542"),
        ("Gül", "#F26BA8"),
        ("Turkuaz", "#2EC4B6")
    ]

    static let categoryColors: [String] = [
        "#34C77B", "#4A90E2", "#F5A623", "#F0607A", "#9D84F7", "#2EC4B6",
        "#FF7A66", "#F5C542", "#8E8E93", "#F26BA8", "#5AC8FA", "#A3794C"
    ]

    static let categoryIcons: [String] = [
        "cart.fill", "fork.knife", "cup.and.saucer.fill", "bus.fill", "car.fill", "fuelpump.fill",
        "airplane", "tram.fill", "doc.text.fill", "bolt.fill", "drop.fill", "wifi",
        "iphone", "house.fill", "sofa.fill", "cross.case.fill", "pills.fill", "heart.fill",
        "tshirt.fill", "bag.fill", "gift.fill", "film.fill", "gamecontroller.fill", "music.note",
        "book.fill", "graduationcap.fill", "pawprint.fill", "figure.run", "dumbbell.fill", "scissors",
        "wrench.and.screwdriver.fill", "creditcard.fill", "banknote.fill", "building.columns.fill", "person.2.fill", "shippingbox.fill"
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red, green, blue: Double
        if cleaned.count == 6 {
            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
        } else {
            red = 0.56
            green = 0.56
            blue = 0.58
        }
        self.init(red: red, green: green, blue: blue)
    }

    static let cardBackground = Color(.secondarySystemGroupedBackground)
    static let pageBackground = Color(.systemGroupedBackground)
    static let chipBackground = Color(.tertiarySystemFill)
}

extension EntryCategory {
    var color: Color { Color(hex: colorHex) }
}

extension AssetType {
    var color: Color { Color(hex: colorHex) }
}

// MARK: - Modifiers

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Color.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )
    }
}

struct InputFieldModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardModifier(padding: padding))
    }

    func inputField() -> some View {
        modifier(InputFieldModifier())
    }
}

// MARK: - Button styles

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.black.opacity(isEnabled ? 0.88 : 0.55))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.tint)
                    .opacity(isEnabled ? 1 : 0.35)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.chipBackground)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
