import CoreGraphics
import Foundation

/// What the recognizer thinks one tile is, before any doubt is raised.
enum TileValue: Equatable, Hashable, Codable, Sendable {
    case joker
    case number(Int)

    var group: TileGroup {
        switch self {
        case .joker: .joker
        case .number(let number): TileGroup(number: number) ?? .joker
        }
    }
}

/// Why a tile cannot be counted until the user decides.
enum TileDoubt: Equatable, Hashable, Codable, Sendable {
    /// A 6 or a 9 whose orientation is unknown (5 vs 10 points).
    case sixOrNine
    /// A shape that may not be a tile (a hand, a card, a shadow).
    case notATile

    /// Prompt on the marker and in the review (UI copy).
    var prompt: String {
        switch self {
        case .sixOrNine: "¿6 o 9?"
        case .notATile: "¿Es una ficha?"
        }
    }
}

/// What the user decided about a doubtful tile.
enum TileResolution: Equatable, Hashable, Codable, Sendable {
    case group(TileGroup)
    case remove
}

/// A rectangle in the frame, in normalized coordinates (0...1, origin at the top left), with a
/// rotation, to draw a marker over a tile.
struct TileFrame: Equatable, Codable, Sendable {
    var center: CGPoint
    var size: CGSize
    /// Radians, clockwise on screen.
    var angle: Double

    static let zero = TileFrame(center: .zero, size: .zero, angle: 0)
}

/// One tile found in a shot.
struct DetectedTile: Identifiable, Equatable, Codable, Sendable {
    enum State: Equatable, Codable, Sendable {
        case value(TileValue)
        case doubt(TileDoubt)
    }

    var id: Int
    var frame: TileFrame
    var state: State
    /// Diagnostics for the test mode: what was read and how sure the recognizer was.
    var note: String = ""
}

/// One frozen frame with what was found in it and what the user corrected.
struct TileShot: Identifiable, Equatable, Codable, Sendable {
    var id: Int
    var tiles: [DetectedTile]
    var resolutions: [Int: TileResolution] = [:]

    /// Tiles still waiting for a decision.
    var doubts: [DetectedTile] {
        tiles.filter { tile in
            if case .doubt = tile.state { resolutions[tile.id] == nil } else { false }
        }
    }

    /// The group a tile counts in; nil while in doubt or when removed. What the user decided
    /// beats what the recognizer read, for doubtful tiles and for the others.
    func group(of tile: DetectedTile) -> TileGroup? {
        if let resolution = resolutions[tile.id] {
            if case .group(let group) = resolution { return group }
            return nil
        }
        if case .value(let value) = tile.state { return value.group }
        return nil
    }

    /// Counts of the tiles that are not in doubt.
    var counts: TileCounts {
        var counts = TileCounts()
        for tile in tiles {
            if let group = group(of: tile) { counts[group] += 1 }
        }
        return counts
    }

    /// Counts as the recognizer first saw them, leaving out every doubt.
    var detectedCounts: TileCounts {
        var counts = TileCounts()
        for tile in tiles {
            if case .value(let value) = tile.state { counts[value.group] += 1 }
        }
        return counts
    }
}
