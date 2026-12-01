import SwiftUI

/// The decorative art of each Game, drawn in a square box of `size` points: matchsticks for
/// Truco, three dice thrown on the felt for Generala and four fanned tiles for Burako. It is
/// shared by the Game cards and the thumbnails of the Matches In progress, and it is hidden
/// from VoiceOver.
struct GameArt: View {
    var kind: GameKind
    var size: CGFloat

    var body: some View {
        Group {
            switch kind {
            case .truco: MatchstickGroup(count: 5)
            case .generala: ThrownDice()
            case .burako: FannedTiles()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// An ivory die with dark pips.
struct DieFace: View {
    var value: Int

    /// The pip centers on a 3 × 3 grid, per face.
    private static let pips: [Int: [(Int, Int)]] = [
        1: [(1, 1)],
        2: [(0, 0), (2, 2)],
        3: [(0, 0), (1, 1), (2, 2)],
        4: [(0, 0), (2, 0), (0, 2), (2, 2)],
        5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
        6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
    ]

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.2)
                    .fill(GeneralaWorld.dieIvory)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: side * 0.06)
                RoundedRectangle(cornerRadius: side * 0.2)
                    .strokeBorder(BurakoWorld.ivoryEdge, lineWidth: 1)
                ForEach(Array((Self.pips[value] ?? []).enumerated()), id: \.offset) { _, cell in
                    Circle()
                        .fill(GeneralaWorld.diePip)
                        .frame(width: side * 0.17, height: side * 0.17)
                        .position(x: side * (0.24 + 0.26 * CGFloat(cell.0)), y: side * (0.24 + 0.26 * CGFloat(cell.1)))
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Three dice thrown on the felt, a little rotated.
private struct ThrownDice: View {
    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            let die = side * 0.42
            ZStack {
                DieFace(value: 5).frame(width: die, height: die).rotationEffect(.degrees(-16))
                    .position(x: side * 0.27, y: side * 0.27)
                DieFace(value: 3).frame(width: die, height: die).rotationEffect(.degrees(12))
                    .position(x: side * 0.73, y: side * 0.31)
                DieFace(value: 6).frame(width: die, height: die).rotationEffect(.degrees(-6))
                    .position(x: side * 0.5, y: side * 0.75)
            }
        }
    }
}

/// Four ivory tiles fanned out, with numbers in the four tile colors.
private struct FannedTiles: View {
    private static let digits = ["3", "7", "9", "5"]
    private static let angles: [Double] = [-18, -6, 6, 18]

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            let height = side * 0.5
            ZStack {
                ForEach(0..<4, id: \.self) { index in
                    Tile(text: Self.digits[index], color: BurakoWorld.tileColors[index], height: height)
                        .rotationEffect(.degrees(Self.angles[index]), anchor: .bottom)
                        .offset(x: (CGFloat(index) - 1.5) * side * 0.17, y: side * 0.05)
                }
            }
            .frame(width: side, height: side)
        }
    }
}

/// A square thumbnail with a Game's world color behind its art, for the Matches In progress.
struct GameThumbnail: View {
    var kind: GameKind
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            GameWorldBackground(kind: kind)
            GameArt(kind: kind, size: size * 0.78)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
        .accessibilityHidden(true)
    }
}

/// The ground of a Game's world, as the Game cards and thumbnails paint it.
struct GameWorldBackground: View {
    var kind: GameKind

    var body: some View {
        switch kind {
        case .truco: TrucoWorld.ground
        case .generala:
            RadialGradient(
                colors: [GeneralaWorld.feltLight, GeneralaWorld.feltDark],
                center: UnitPoint(x: 0.3, y: 0.2),
                startRadius: 0,
                endRadius: 400
            )
        case .burako: BurakoWorld.ground
        }
    }
}

/// A Game's title in its display face. Each face is sized so its capital letters have the same
/// height, and the view's box is trimmed to exactly that cap height, so the three titles share
/// one optical height and one baseline distance to what is below them, whatever the face's
/// own ascent and descent.
struct GameTitle: View {
    var kind: GameKind
    /// The cap height, in points, at the default Dynamic Type size.
    @ScaledMetric(relativeTo: .title) private var capHeight: CGFloat = 22

    var body: some View {
        let font = kind.displayFont
        let metrics = font.capMetrics(capHeight: capHeight)
        Text(kind.displayName)
            .font(.custom(font.rawValue, fixedSize: metrics.size))
            .padding(.top, -metrics.topTrim)
            .padding(.bottom, -metrics.bottomTrim)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityAddTraits(.isHeader)
    }
}

extension DisplayFont {
    /// The font size that gives capital letters `capHeight` points tall, and how much of the
    /// line box lies above the capitals and below the baseline.
    func capMetrics(capHeight: CGFloat) -> (size: CGFloat, topTrim: CGFloat, bottomTrim: CGFloat) {
        guard let reference = UIFont(name: rawValue, size: 1000), reference.capHeight > 0 else {
            return (capHeight / 0.7, 0, 0)
        }
        let size = capHeight * 1000 / reference.capHeight
        let scale = size / 1000
        let ascent = reference.ascender * scale
        let lineHeight = reference.lineHeight * scale
        return (size, ascent - capHeight, lineHeight - ascent)
    }
}

extension GameKind {
    var displayFont: DisplayFont {
        switch self {
        case .truco: .bevan
        case .generala: .abrilFatface
        case .burako: .alfaSlabOne
        }
    }
}

#Preview("Art") {
    HStack(spacing: 12) {
        ForEach(GameKind.allCases, id: \.self) { kind in
            VStack(spacing: 8) {
                GameThumbnail(kind: kind)
                ZStack { GameWorldBackground(kind: kind); GameArt(kind: kind, size: 70) }
                    .frame(width: 110, height: 110)
                GameTitle(kind: kind)
            }
        }
    }
    .padding()
}
