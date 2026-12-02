import Foundation

/// The running count of a field across shots: what each shot found, the user's decisions on
/// doubts and the +/- adjustments per group. The total stays blocked while a doubt is open.
struct TileTally: Equatable, Sendable {
    private(set) var shots: [TileShot] = []
    /// Steppers of the review: a signed delta per group over what the shots found.
    private(set) var adjustments: [TileGroup: Int] = [:]

    var isEmpty: Bool { shots.isEmpty }

    mutating func add(_ shot: TileShot) {
        shots.append(shot)
    }

    mutating func resolve(tile: Int, inShot shotID: Int, as resolution: TileResolution) {
        guard let index = shots.firstIndex(where: { $0.id == shotID }) else { return }
        shots[index].resolutions[tile] = resolution
    }

    /// Takes back a decision.
    mutating func reopen(tile: Int, inShot shotID: Int) {
        guard let index = shots.firstIndex(where: { $0.id == shotID }) else { return }
        shots[index].resolutions[tile] = nil
    }

    /// Counts of the tiles found, without the adjustments.
    var found: TileCounts {
        shots.reduce(TileCounts()) { $0 + $1.counts }
    }

    /// Counts the review shows and the total uses: found plus adjustments, never below zero.
    var counts: TileCounts {
        var counts = found
        for group in TileGroup.allCases { counts[group] = found[group] + (adjustments[group] ?? 0) }
        return counts
    }

    func count(_ group: TileGroup) -> Int { counts[group] }

    mutating func setCount(_ count: Int, for group: TileGroup) {
        adjustments[group] = max(count, 0) - found[group]
    }

    mutating func step(_ group: TileGroup, by delta: Int) {
        setCount(count(group) + delta, for: group)
    }

    /// Doubts still open, as (shot, tile).
    var openDoubts: [(shot: Int, tile: DetectedTile)] {
        shots.flatMap { shot in shot.doubts.map { (shot.id, $0) } }
    }

    var hasDoubts: Bool { !openDoubts.isEmpty }

    /// The total that goes into the field; nil while a doubt blocks it.
    var total: Int? { hasDoubts ? nil : counts.points }

    static func == (lhs: TileTally, rhs: TileTally) -> Bool {
        lhs.shots == rhs.shots && lhs.adjustments == rhs.adjustments
    }
}
