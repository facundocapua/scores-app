import Foundation

/// The tile value groups of Burako (SPEC §4.3). Points depend only on the number on the tile,
/// never on its color. A tile with no number is a joker.
enum TileGroup: Int, CaseIterable, Hashable, Codable, Sendable {
    case joker
    case two
    case one
    case eightToThirteen
    case threeToSeven

    /// Points of one tile of this group.
    var points: Int {
        switch self {
        case .joker: 50
        case .two: 20
        case .one: 15
        case .eightToThirteen: 10
        case .threeToSeven: 5
        }
    }

    /// The group of a numbered tile; nil outside 1...13.
    init?(number: Int) {
        switch number {
        case 1: self = .one
        case 2: self = .two
        case 3...7: self = .threeToSeven
        case 8...13: self = .eightToThirteen
        default: return nil
        }
    }

    /// Row title in the review (UI copy).
    var title: String {
        switch self {
        case .joker: "Comodín"
        case .two: "Del 2"
        case .one: "Del 1"
        case .eightToThirteen: "Del 8 al 13"
        case .threeToSeven: "Del 3 al 7"
        }
    }

    /// Short English label for the test-mode log.
    var logKey: String {
        switch self {
        case .joker: "joker"
        case .two: "2"
        case .one: "1"
        case .eightToThirteen: "8-13"
        case .threeToSeven: "3-7"
        }
    }

    /// "Del 8 al 13: 4 fichas, 40 puntos", as VoiceOver reads a group row.
    func spoken(count: Int) -> String {
        let tiles = count == 1 ? "1 ficha" : "\(count) fichas"
        return "\(title): \(tiles), \(count * points) puntos"
    }
}

/// Counts of tiles per group.
struct TileCounts: Equatable, Codable, Sendable {
    private var storage: [TileGroup: Int] = [:]

    init() {}

    subscript(group: TileGroup) -> Int {
        get { storage[group] ?? 0 }
        set { storage[group] = max(newValue, 0) }
    }

    var tiles: Int { TileGroup.allCases.reduce(0) { $0 + self[$1] } }
    var points: Int { TileGroup.allCases.reduce(0) { $0 + self[$1] * $1.points } }

    static func + (lhs: TileCounts, rhs: TileCounts) -> TileCounts {
        var result = lhs
        for group in TileGroup.allCases { result[group] = lhs[group] + rhs[group] }
        return result
    }
}
