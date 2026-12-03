import SwiftUI

/// Colors of the counter that are not in the Burako world yet (ContrastTests covers them).
extension BurakoWorld {
    /// Marker outline under the colored stroke, so it reads over any photo.
    static let markerHalo = Color.black.opacity(0.75)
}

/// The rotated outline of a tile over a frame.
struct TileOutline: Shape {
    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.14)
    }
}

/// Markers over a frame: one per tile, a "?" badge on the doubtful ones. `onSelect` makes them
/// tappable, with at least 44 pt targets.
struct TileMarkers: View {
    var tiles: [DetectedTile]
    /// Tiles that need a decision.
    var doubtIDs: Set<Int> = []
    var showNotes = false
    var onSelect: ((DetectedTile) -> Void)?

    var body: some View {
        GeometryReader { proxy in
            ForEach(tiles) { tile in
                marker(tile, in: proxy.size)
            }
        }
    }

    @ViewBuilder
    private func marker(_ tile: DetectedTile, in size: CGSize) -> some View {
        let frame = tile.frame
        let width = frame.size.width * size.height
        let height = frame.size.height * size.height
        let isDoubt = doubtIDs.contains(tile.id)
        let center = CGPoint(x: frame.center.x * size.width, y: frame.center.y * size.height)
        let content = ZStack {
            TileOutline()
                .stroke(BurakoWorld.markerHalo, lineWidth: 5)
                .frame(width: width, height: height)
                .rotationEffect(.radians(frame.angle))
            TileOutline()
                .stroke(isDoubt ? BurakoWorld.end : BurakoWorld.action, style: StrokeStyle(lineWidth: isDoubt ? 4 : 2.5, dash: isDoubt ? [6, 4] : []))
                .frame(width: width, height: height)
                .rotationEffect(.radians(frame.angle))
            if isDoubt {
                Text("?")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(BurakoWorld.ground2)
                    .frame(width: 24, height: 24)
                    .background(BurakoWorld.end, in: Circle())
            }
            if showNotes, !tile.note.isEmpty {
                Text(tile.note)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(2)
                    .background(.black.opacity(0.7))
                    .offset(y: height / 2 + 8)
            }
        }
        .frame(width: max(width, 44) + 20, height: max(height, 44) + 20)
        .position(center)

        if let onSelect {
            Button { onSelect(tile) } label: { content.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(isDoubt ? "Ficha con duda: \(tile.noteForSpeech)" : "Ficha")
        } else {
            content.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension DetectedTile {
    var noteForSpeech: String {
        if case .doubt(let doubt) = state { return doubt.prompt }
        return ""
    }
}
