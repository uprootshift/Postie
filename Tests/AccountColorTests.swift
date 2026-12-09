import Foundation
import SwiftUI
import Testing
@testable import Postie

struct AccountColorTests {
    @Test("The palette is the eight specified colors, in order")
    func paletteOrder() {
        #expect(AccountColor.palette.map(\.hex) == [
            "#E5484D", "#F2A33A", "#3FA34D", "#2F80ED", "#8E5BD9", "#14A3A3", "#D6559B", "#8C7A5B"
        ])
    }

    @Test("A new account takes the first unused palette color; past eight, the palette cycles by index")
    func automaticAssignment() {
        let palette = AccountColor.palette
        #expect(AccountColor.automatic(index: 0, used: []) == palette[0])
        #expect(AccountColor.automatic(index: 2, used: [palette[0], palette[1]]) == palette[2])
        // A gap: palette[1] is free even though a later color is taken.
        #expect(AccountColor.automatic(index: 3, used: [palette[0], palette[2]]) == palette[1])
        let all = Set(palette)
        for index in [8, 9, 15, 20] {
            #expect(AccountColor.automatic(index: index, used: all) == palette[index % palette.count])
        }
    }

    @Test("Text on any account color has a WCAG contrast of at least 4.5:1")
    func contrastingTextMeetsRatio() {
        var colors = AccountColor.palette
        let steps = stride(from: 0.0, through: 1.0, by: 0.125)
        for r in steps { for g in steps { for b in steps { colors.append(AccountColor(red: r, green: g, blue: b)) } } }
        func decode(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        for color in colors {
            let luminance = 0.2126 * decode(color.red) + 0.7152 * decode(color.green) + 0.0722 * decode(color.blue)
            let textLuminance = color.textIsBlack ? 0.0 : 1.0
            let lighter = max(luminance, textLuminance), darker = min(luminance, textLuminance)
            let ratio = (lighter + 0.05) / (darker + 0.05)
            #expect(ratio >= 4.5, "contrast \(ratio) for \(color)")
        }
    }

    @Test("Hex round-trips, malformed input is rejected, and picked colors are clamped to sRGB")
    func hexRoundTripAndClamp() {
        for color in AccountColor.palette {
            #expect(AccountColor(hex: color.hex) == color)
        }
        #expect(AccountColor.palette[0].hex == "#E5484D")
        #expect(AccountColor(hex: "#2f80ed")?.hex == "#2F80ED")
        for bad in ["", "E5484D", "#E5484", "#E5484DD", "#GG0000", "red", " #E5484D"] {
            #expect(AccountColor(hex: bad) == nil, "\(bad)")
        }
        // Components outside 0...1 (wide-gamut picks) clamp instead of overflowing.
        let wide = AccountColor(Color(.displayP3, red: 1, green: 0, blue: 0))
        for component in [wide.red, wide.green, wide.blue] { #expect((0...1).contains(component)) }
        #expect(wide.hex.count == 7)
        let converted = AccountColor(Color(.sRGB, red: 0.5, green: 0.25, blue: 1))
        #expect(converted.hex == "#8040FF")
    }
}
