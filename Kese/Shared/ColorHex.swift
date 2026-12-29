import SwiftUI

extension Color {
    /// "#5FD39B" → Color. Falls back to grey for malformed input.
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
}
