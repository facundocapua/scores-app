import SwiftUI

/// The result as a picture to share (SPEC §5.5): 4:5, in the Game's world, with the winner,
/// the final scores, the Game, the date and a small Porotos mark. It uses fixed sizes: it is an
/// image, so it does not follow the screen's Dynamic Type or color scheme.
struct ShareCardView: View {
    static let size = CGSize(width: 360, height: 450)

    var entry: HistoryEntry

    private var world: Style { Style(kind: entry.kind) }
    private var rows: [HistoryEntry.Participant] { Array(entry.ranking.prefix(6)) }
    private var rowHeight: CGFloat { entry.participants.count <= 3 ? 52 : 40 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(ShareCardText.title(entry))
                    .font(.system(size: 15, weight: .bold))
                    .textCase(.uppercase)
                    .tracking(1.4)
                Spacer()
                Text(ShareCardText.date(entry))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(world.dim)
            }
            Spacer(minLength: 8)
            Text(ShareCardText.headline(entry))
                .font(world.headlineFont)
                .foregroundStyle(world.highlight)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            if entry.endedEarly {
                Text("Terminada antes")
                    .font(.system(size: 14))
                    .foregroundStyle(world.dim)
                    .padding(.top, 2)
            }
            Spacer(minLength: 12)
            VStack(spacing: 0) {
                ForEach(rows) { participant in row(participant) }
            }
            Spacer(minLength: 12)
            Text("Porotos")
                .font(DisplayFont.shrikhand.fixed(20))
                .foregroundStyle(world.dim)
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height)
        .foregroundStyle(world.ink)
        .background(world.background)
        .environment(\.colorScheme, entry.kind == .truco ? .light : .dark)
    }

    private func row(_ participant: HistoryEntry.Participant) -> some View {
        HStack(spacing: 10) {
            if entry.participants.count > 2 {
                Text(Outcome.ordinal(participant.position))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(participant.isWinner ? world.highlight : world.dim)
                    .frame(width: 36, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(participant.name)
                    .font(world.nameFont)
                    .foregroundStyle(participant.isWinner ? world.highlight : world.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if participant.isTeam, !participant.players.isEmpty, entry.participants.count <= 3 {
                    Text(participant.players.joined(separator: ", "))
                        .font(.system(size: 13))
                        .foregroundStyle(world.dim)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if entry.kind == .burako {
                TileNumber(value: participant.score, height: rowHeight > 44 ? 34 : 28)
            } else {
                Text("\(participant.score)")
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
            }
        }
        .frame(height: rowHeight)
    }

    /// The Game's world, as flat values for the picture.
    private struct Style {
        var background: AnyShapeStyle
        var ink: Color
        var dim: Color
        var highlight: Color
        var headlineFont: Font
        var nameFont: Font

        init(kind: GameKind) {
            switch kind {
            case .truco:
                background = AnyShapeStyle(TrucoWorld.paper)
                ink = TrucoWorld.ground
                dim = Color(hex: 0x6B5D4E)
                highlight = TrucoWorld.head
                headlineFont = DisplayFont.bevan.fixed(40)
                nameFont = DisplayFont.bevan.fixed(22)
            case .generala:
                background = AnyShapeStyle(
                    RadialGradient(
                        colors: [GeneralaWorld.feltLight, GeneralaWorld.felt, GeneralaWorld.feltDark],
                        center: UnitPoint(x: 0.5, y: 0.2), startRadius: 0, endRadius: 520
                    )
                )
                ink = GeneralaWorld.ink
                dim = GeneralaWorld.dim
                highlight = GeneralaWorld.brass
                headlineFont = DisplayFont.abrilFatface.fixed(40)
                nameFont = DisplayFont.abrilFatface.fixed(22)
            case .burako:
                background = AnyShapeStyle(
                    RadialGradient(
                        colors: [BurakoWorld.ground, BurakoWorld.ground2],
                        center: UnitPoint(x: 0.5, y: 0.2), startRadius: 0, endRadius: 520
                    )
                )
                ink = BurakoWorld.ink
                dim = BurakoWorld.dim
                highlight = BurakoWorld.action
                headlineFont = DisplayFont.alfaSlabOne.fixed(34)
                nameFont = DisplayFont.alfaSlabOne.fixed(18)
            }
        }
    }
}

/// Renders the card to a PNG, on the device and with nothing saved (no network, no Photos).
@MainActor
enum ShareCardRenderer {
    /// Points to pixels: 360 × 450 pt at 3x is 1080 × 1350 px.
    static let scale: CGFloat = 3

    static func image(for entry: HistoryEntry) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(entry: entry))
        renderer.scale = scale
        return renderer.uiImage
    }

    static func png(for entry: HistoryEntry) -> Data? {
        image(for: entry)?.pngData()
    }
}

/// What the share sheet receives: the card as a PNG file.
struct ShareCardImage: Transferable {
    var png: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
    }
}

/// "Compartir" for a Finished Match: the card as an image, with the plain text as the message.
/// While the picture is still being drawn, it shares just the text.
struct ShareResultButton: View {
    var entry: HistoryEntry

    @State private var png: Data?

    var body: some View {
        let message = ShareCardText.message(entry)
        Group {
            if let png {
                ShareLink(
                    item: ShareCardImage(png: png),
                    message: Text(message),
                    preview: SharePreview(message, image: Image(uiImage: UIImage(data: png) ?? UIImage()))
                ) { label }
            } else {
                ShareLink(item: message) { label }
            }
        }
        .task(id: entry.id) { png = ShareCardRenderer.png(for: entry) }
    }

    private var label: some View {
        Label("Compartir", systemImage: "square.and.arrow.up")
            .frame(minHeight: 44)
    }
}
