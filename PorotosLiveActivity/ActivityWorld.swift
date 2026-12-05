import SwiftUI

/// The colors and display font of each Game's world (`DESIGN.md`), repeated here because the
/// extension is its own module. The fonts are bundled in the extension too (only the three
/// worlds' faces, about 280 KB): without them the numbers would fall back to the system font
/// and lose the identity that makes the activity recognizable on the Lock Screen.
struct ActivityWorld {
    var background: Color
    var ink: Color
    var dim: Color
    var accent: Color
    var font: String
    var symbol: String

    init(kind: String) {
        switch kind {
        case "generala":
            self.init(0x0D5A3B, ink: 0xF4F0E2, dim: 0xD2E6DA, accent: 0xD8B45A, font: "AbrilFatface-Regular", symbol: "die.face.5")
        case "burako":
            self.init(0x123B40, ink: 0xEAF2F0, dim: 0x9DB9B6, accent: 0xF2C14E, font: "AlfaSlabOne-Regular", symbol: "square.grid.2x2")
        default:
            self.init(0x17120F, ink: 0xF3E9D8, dim: 0xA8998A, accent: 0xF2B33D, font: "Bevan-Regular", symbol: "flame")
        }
    }

    private init(_ background: UInt32, ink: UInt32, dim: UInt32, accent: UInt32, font: String, symbol: String) {
        self.background = Color(hex: background)
        self.ink = Color(hex: ink)
        self.dim = Color(hex: dim)
        self.accent = Color(hex: accent)
        self.font = font
        self.symbol = symbol
    }

    /// Display numbers and titles. They scale with Dynamic Type like the rest of the Lock Screen.
    func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(font, size: size, relativeTo: style)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
