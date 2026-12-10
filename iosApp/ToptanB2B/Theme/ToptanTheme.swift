import SwiftUI

enum ToptanTheme {
    // Trendyol-inspired marketplace palette
    static let trendyolOrange = Color(hex: 0xF27A1A)
    static let trendyolOrangeDark = Color(hex: 0xD9650B)
    static let trendyolOrangeSoft = Color(hex: 0xFFF3E8)

    static let navyHeader = Color(hex: 0x1A1D24)
    static let slateCard = Color(hex: 0x252A34)
    static let pageBackground = Color(.systemGroupedBackground)
    static let cardBackground = Color(.secondarySystemGroupedBackground)

    // Backward-compatible semantic aliases updated to match the marketplace theme
    static let primaryBlue = trendyolOrange
    static let primaryBlueDark = trendyolOrangeDark
    static let emerald = Color(hex: 0x0BC15C)
    static let amber = Color(hex: 0xF59E0B)
    static let gold = Color(hex: 0xF59E0B)
    static let dangerRed = Color(hex: 0xEF4444)
    static let purple = Color(hex: 0x8B5CF6)
    static let silver = Color(hex: 0x94A3B8)
    static let platinum = Color(hex: 0xE5E7EB)
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

extension String {
    /// Türkçe klavyedeki virgül (,) ve nokta (.) ondalık ayracıyla güvenli Double dönüşümü
    func toLocaleDouble() -> Double? {
        let cleaned = self
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}
