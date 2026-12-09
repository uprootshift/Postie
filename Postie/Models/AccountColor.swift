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

    static let palette: [AccountColor] = [
        0xE5484D, 0xF2A33A, 0x3FA34D, 0x2F80ED, 0x8E5BD9, 0x14A3A3, 0xD6559B, 0x8C7A5B
    ].map { AccountColor(rgb: $0) }

    /// The first palette color no other account uses; when all are taken, the palette cycles by index.
    static func automatic(index: Int, used: Set<AccountColor>) -> AccountColor {
        palette.first { !used.contains($0) } ?? palette[index % palette.count]
    }
}
