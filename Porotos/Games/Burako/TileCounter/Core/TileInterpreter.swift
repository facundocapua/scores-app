import Foundation

/// What the text recognizer read on a tile's crop.
struct TileReading: Equatable, Codable, Sendable {
    /// The digits read, as a number. May be outside 1...13 when the recognizer misread.
    var number: Int
    var confidence: Double

    var isValid: Bool { (1...13).contains(number) }
}

/// Where the underline of a 6 or a 9 was seen on the crop.
enum Underline: String, Equatable, Codable, Sendable {
    /// Under the glyph, as the crop is: the crop is upright.
    case below
    /// Over the glyph: the crop is upside down.
    case above
    /// No underline seen (a 6 or 9 with no mark, or a blurry shot).
    case none
}

/// What the vision layer measured on one tile, before deciding what it is. The crop is the
/// tile straightened with a guessed "up"; `flipped` is the same crop turned 180 degrees.
struct RawTile: Equatable, Codable, Sendable {
    var id: Int
    var frame: TileFrame
    /// The tiles of one meld (touching tiles) share a group and the same orientation.
    var meld: Int
    /// How much it looks like a tile, 0...1.
    var tileScore: Double
    var upright: TileReading?
    var flipped: TileReading?
    var underline: Underline
    /// Something that looks like digits was found but is not a tile number.
    var misread: Bool = false
}

/// Turns raw measurements into tiles and doubts (SPEC §4.3; issue "count tile points with the
/// camera"). Pure: no Vision, no images.
enum TileInterpreter {
    /// Below this the recognizer's reading is ignored.
    static let minimumConfidence = 0.4
    /// A shape with a lower score is not trusted as a tile: the user decides.
    static let trustedTileScore = 0.6

    private enum Orientation { case upright, flipped }

    private struct Evidence {
        var tile: RawTile
        /// The number if the crop is read as it is, when it is not a 6 or a 9.
        var plainValue: Int?
        /// For a 6 or a 9: the glyph as it looks on the crop.
        var shapeSixNine: Int?
        var orientation: Orientation?
    }

    static func interpret(_ tiles: [RawTile]) -> [DetectedTile] {
        var evidence = tiles.map(gather)

        // The orientation of a meld: the tiles that know theirs vote for the rest.
        var votes: [Int: (upright: Int, flipped: Int)] = [:]
        for item in evidence {
            guard let orientation = item.orientation else { continue }
            var vote = votes[item.tile.meld] ?? (0, 0)
            if orientation == .upright { vote.upright += 1 } else { vote.flipped += 1 }
            votes[item.tile.meld] = vote
        }
        for index in evidence.indices where evidence[index].orientation == nil {
            guard let vote = votes[evidence[index].tile.meld] else { continue }
            if vote.upright > vote.flipped {
                evidence[index].orientation = .upright
            } else if vote.flipped > vote.upright {
                evidence[index].orientation = .flipped
            }
        }

        return evidence.map(decide)
    }

    private static func gather(_ tile: RawTile) -> Evidence {
        var evidence = Evidence(tile: tile)
        let upright = usable(tile.upright)
        let flipped = usable(tile.flipped)

        let sixNines = [upright?.number, flipped?.number].compactMap { $0 }.filter { $0 == 6 || $0 == 9 }
        if !sixNines.isEmpty {
            // A 6 turned upside down is a 9 (and the other way around): the reading says
            // nothing about which one it is until the orientation is known.
            if let number = upright?.number, number == 6 || number == 9 {
                evidence.shapeSixNine = number
            } else if let number = flipped?.number {
                evidence.shapeSixNine = number == 6 ? 9 : 6
            }
            switch tile.underline {
            case .below: evidence.orientation = .upright
            case .above: evidence.orientation = .flipped
            case .none: break
            }
            return evidence
        }

        switch (upright, flipped) {
        case let (upright?, flipped?):
            evidence.plainValue = upright.confidence >= flipped.confidence ? upright.number : flipped.number
            // The same number both ways (an 8) says nothing about the orientation.
            if upright.number != flipped.number, abs(upright.confidence - flipped.confidence) >= 0.15 {
                evidence.orientation = upright.confidence > flipped.confidence ? .upright : .flipped
            }
        case let (upright?, nil):
            evidence.plainValue = upright.number
            evidence.orientation = .upright
        case let (nil, flipped?):
            evidence.plainValue = flipped.number
            evidence.orientation = .flipped
        case (nil, nil):
            break
        }
        return evidence
    }

    private static func usable(_ reading: TileReading?) -> TileReading? {
        guard let reading, reading.isValid, reading.confidence >= minimumConfidence else { return nil }
        return reading
    }

    private static func decide(_ evidence: Evidence) -> DetectedTile {
        let tile = evidence.tile
        func make(_ state: DetectedTile.State, _ note: String) -> DetectedTile {
            DetectedTile(id: tile.id, frame: tile.frame, state: state, note: note)
        }

        if let shape = evidence.shapeSixNine {
            switch evidence.orientation {
            case .upright?: return make(.value(.number(shape)), "\(shape) (upright)")
            case .flipped?:
                let value = shape == 6 ? 9 : 6
                return make(.value(.number(value)), "\(value) (turned)")
            case nil: return make(.doubt(.sixOrNine), "6 or 9")
            }
        }
        if let value = evidence.plainValue {
            if tile.tileScore < trustedTileScore { return make(.doubt(.notATile), "read \(value), low tile score") }
            return make(.value(.number(value)), "\(value)")
        }
        if tile.misread || tile.tileScore < trustedTileScore {
            return make(.doubt(.notATile), tile.misread ? "digits not a tile number" : "no number, low tile score")
        }
        return make(.value(.joker), "no number")
    }
}
