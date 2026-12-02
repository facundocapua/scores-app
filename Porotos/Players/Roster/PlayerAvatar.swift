import SwiftUI

/// The color and initial of a Player's avatar. Derived from the name, never stored, so the
/// same name always looks the same (SPEC §5.2).
enum AvatarPalette {
    /// Brand beans and the Game worlds. Each one carries white initials at 4.5:1 or more
    /// (checked in `ContrastTests`).
    static let colors: [UInt32] = [
        0x8E2A23,  // poroto colorado (brand red)
        0x2B211C,  // poroto negro
        0x8A5A00,  // poroto dorado
        0x0D5A3B,  // Generala felt
        0x1F6F78,  // Burako teal
        0xB5361F,  // Truco match head
        0x4B3F8F,  // indigo
        0x2F5D8C,  // blue
        0x8A3F63,  // plum
        0x6B4A2B,  // Truco wood, darkened
    ]

    /// A stable index for a name: FNV-1a over the comparison key (case and accents ignored),
    /// since `hashValue` changes on every launch.
    static func index(for name: String) -> Int {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in PlayerName.key(name).utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return Int(hash % UInt64(colors.count))
    }

    static func hex(for name: String) -> UInt32 {
        colors[index(for: name)]
    }

    static func color(for name: String) -> Color {
        Color(hex: hex(for: name))
    }

    /// The first letter, uppercased.
    static func initial(of name: String) -> String {
        guard let first = PlayerName.cleaned(name).first else { return "?" }
        return String(first).uppercased()
    }
}

/// A round avatar with the Player's initial. Decorative: the name is always next to it.
struct PlayerAvatar: View {
    var name: String
    @ScaledMetric(relativeTo: .body) private var scaledSize = 28
    /// Grows with the text but stays small enough to leave room for the name at the largest sizes.
    private var size: CGFloat { min(scaledSize, 40) }

    var body: some View {
        Text(AvatarPalette.initial(of: name))
            .font(.system(size: size * 0.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white)
            .frame(width: size, height: size)
            .background(AvatarPalette.color(for: name), in: Circle())
            .accessibilityHidden(true)
    }
}

/// The mark of a seated Player on a chip or a picker row: the Turn number, or a check when
/// the table has no Turn order (Teams).
struct SeatBadge: View {
    var turn: Int?

    var body: some View {
        Group {
            if let turn {
                Text("\(turn)")
                    .font(.footnote.weight(.bold).monospacedDigit())
            } else {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
            }
        }
        .foregroundStyle(Color.onBrand)
        .frame(minWidth: 22, minHeight: 22)
        .background(Color.brandFill, in: Circle())
        .accessibilityHidden(true)
    }
}
