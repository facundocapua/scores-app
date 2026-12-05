import Foundation

/// What the text recognizer read on a tile's crop.
struct TileReading: Equatable, Codable, Sendable {
    /// The digits read, as a number. May be outside 1...13 when the recognizer misread.
    var number: Int
    var confidence: Double

    var isValid: Bool { (1...13).contains(number) }
}

/// What the vision layer measured on one tile, before deciding what it is. A tile is found by
/// its embossed circle; the number is on the side opposite the circle, so the crop it was read
/// on is already turned upright (ADR 0003).
struct RawTile: Equatable, Codable, Sendable {
    var id: Int
    var frame: TileFrame
    /// How clearly the circle was seen, around 1.
    var circleSupport: Double
    /// The number read on the side opposite the circle.
    var reading: TileReading?
    /// Something that looks like digits was found but is not a tile number.
    var misread: Bool = false
    /// The side opposite the circle is not clearly the one with the number: another side of
    /// the tile also read as a number, so a 6 and a 9 cannot be told apart.
    var orientationUnsure: Bool = false
    /// Ink on the side opposite the circle shaped like the face drawn on a joker.
    var jokerShapedInk: Bool = false
    /// Printed ink was seen there at all.
    var hasInk: Bool = false
    /// The tile reaches past the edge of the frame, so the number may be cut.
    var cutByEdge: Bool = false
    /// What the ink looked like, for the test mode's notes.
    var inkNote: String = ""
}

/// Turns raw measurements into tiles and doubts (SPEC §4.3). Pure: no Vision, no images.
enum TileInterpreter {
    /// Below this the recognizer's reading is ignored.
    static let minimumConfidence = 0.4
    /// A circle seen with less support than this is not trusted to be a joker on its own.
    static let trustedSupport = 0.9

    static func interpret(_ tiles: [RawTile]) -> [DetectedTile] {
        tiles.map(decide)
    }

    private static func decide(_ tile: RawTile) -> DetectedTile {
        func make(_ state: DetectedTile.State, _ note: String) -> DetectedTile {
            DetectedTile(id: tile.id, frame: tile.frame, state: state, note: tile.inkNote.isEmpty ? note : "\(note) [\(tile.inkNote)]")
        }

        // A tile cut by the edge of the frame may show only part of its number: ask.
        if tile.cutByEdge {
            return make(.doubt(.notATile), "cut by the edge of the frame")
        }

        if let reading = tile.reading, reading.isValid, reading.confidence >= minimumConfidence {
            // A faint circle may be a bowl of an 8 or a mark on the table, not a tile.
            if tile.circleSupport < trustedSupport {
                return make(.doubt(.notATile), "read \(reading.number), faint circle")
            }
            // The circle says where the number is upright, so a 6 is not a 9. Only when the
            // orientation itself is in question does the app ask.
            if reading.number == 6 || reading.number == 9, tile.orientationUnsure {
                return make(.doubt(.sixOrNine), "6 or 9, orientation unsure")
            }
            return make(.value(.number(reading.number)), "\(reading.number)")
        }
        // The face of a joker makes the recognizer see odd digits: with no number and the shape
        // of a face, it is a joker whatever else was read.
        if tile.jokerShapedInk, tile.circleSupport >= trustedSupport {
            return make(.value(.joker), "face, no number")
        }
        if tile.misread {
            return make(.doubt(.notATile), "digits not a tile number")
        }
        if tile.hasInk {
            return make(.doubt(.notATile), "ink I could not read")
        }
        return make(.doubt(.notATile), "circle with nothing printed")
    }
}
