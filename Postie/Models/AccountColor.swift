import AppKit
import SwiftUI

/// An account's color, as sRGB components in 0...1.
nonisolated struct AccountColor: Sendable, Hashable {
    var red: Double
    var green: Double
    var blue: Double

    private init(rgb: Int) {
        red = Double((rgb >> 16) & 0xFF) / 255
        green = Double((rgb >> 8) & 0xFF) / 255
        blue = Double(rgb & 0xFF) / 255
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Parses `#RRGGBB`; anything else is nil.
    init?(hex: String) {
        let digits = hex.dropFirst()
        guard hex.hasPrefix("#"), digits.count == 6, digits.allSatisfy(\.isHexDigit), let rgb = Int(digits, radix: 16) else { return nil }
        self.init(rgb: rgb)
    }

    /// A picked color converted to sRGB, each component clamped to 0...1.
    init(_ color: Color) {
        let srgb = NSColor(color).usingColorSpace(.sRGB) ?? .black
        func clamp(_ value: CGFloat) -> Double { min(1, max(0, Double(value))) }
        self.init(red: clamp(srgb.redComponent), green: clamp(srgb.greenComponent), blue: clamp(srgb.blueComponent))
    }

    /// `#RRGGBB`, 8 bits per component.
    var hex: String {
        func byte(_ value: Double) -> Int { Int((min(1, max(0, value)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    static let palette: [AccountColor] = [
        0xE5484D, 0xF2A33A, 0x3FA34D, 0x2F80ED, 0x8E5BD9, 0x14A3A3, 0xD6559B, 0x8C7A5B
    ].map { AccountColor(rgb: $0) }

    /// The first palette color no other account uses; when all are taken, the palette cycles by index.
    static func automatic(index: Int, used: Set<AccountColor>) -> AccountColor {
        palette.first { !used.contains($0) } ?? palette[index % palette.count]
    }

    /// Black or white, whichever has the higher WCAG contrast against this color.
    var textIsBlack: Bool {
        let black = (luminance + 0.05) / 0.05
        let white = 1.05 / (luminance + 0.05)
        return black >= white
    }

    var contrastingTextColor: Color { textIsBlack ? .black : .white }

    /// WCAG relative luminance from gamma-decoded sRGB components.
    var luminance: Double {
        func decode(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * decode(red) + 0.7152 * decode(green) + 0.0722 * decode(blue)
    }
}
