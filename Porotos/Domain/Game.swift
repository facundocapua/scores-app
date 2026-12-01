import Foundation

/// One of the supported Games (see `GLOSSARY.md`).
enum GameKind: String, Codable, CaseIterable, Sendable {
    case truco
    case generala
    case burako

    /// The name shown in the UI.
    var displayName: String {
        switch self {
        case .truco: "Truco"
        case .generala: "Generala"
        case .burako: "Burako"
        }
    }
}

/// What defines a Game (SPEC §3.6). The rest of the app (Home, History, Players, Undo,
/// ending and discarding) is shared and works with any `GameRules`.
///
/// Everything here is pure logic: scores, the end of the Match and the Winners are always
/// computed from the Entries and never stored (ADR 0001).
protocol GameRules {
    /// The rule options chosen when the Match is created.
    associatedtype Variant: Codable & Equatable & Sendable
    /// Each scoring action (a point, a Scoresheet cell, a Hand).
    associatedtype Entry: Codable & Equatable & Sendable

    static var kind: GameKind { get }

    /// The standard Argentine Variant, used the first time the Game is played.
    static var standardVariant: Variant { get }

    /// The Participants proposed the first time (for example, "Nosotros" and "Ellos").
    static var initialParticipants: [ParticipantDraft] { get }

    /// Whether the Game's minimum is met to start the Match.
    static func canStart(with participants: [ParticipantDraft]) -> Bool

    /// Scores, end and Winners according to the rules, ignoring Ended early.
    static func outcome(variant: Variant, participantCount: Int, entries: [Entry]) -> Outcome

    /// The name a Team goes back to when its name is cleared (SPEC §3.3). By default, the one
    /// proposed the first time.
    static func defaultTeamName(at index: Int, players: [String]) -> String
}

extension GameRules {
    static func defaultTeamName(at index: Int, players: [String]) -> String {
        guard initialParticipants.indices.contains(index) else { return "" }
        return initialParticipants[index].teamName ?? ""
    }

    /// A Variant can be chosen mid-Match only if it doesn't end the Match on the spot
    /// (SPEC §6.4): for example, Truco to 15 when a Team already has 15 or more.
    static func allows(_ variant: Variant, participantCount: Int, entries: [Entry]) -> Bool {
        !outcome(variant: variant, participantCount: participantCount, entries: entries).isFinished
    }
}

/// A Game whose Participants can change order mid-Match (SPEC §6.4, ADR 0002): Generala and
/// individual Burako.
protocol ReorderableGame: GameRules {
    /// Reorders the Entries in `log` (`order[newPosition] == oldPosition`).
    static func reorder(_ order: [Int], participantCount: Int, log: inout EntryLog<Entry>)
    /// The half-entered draft, reordered the same way.
    static func reorder(draft: Data, order: [Int]) -> Data
}

extension ReorderableGame {
    static func reorder(draft: Data, order: [Int]) -> Data { draft }
}

/// What is computed from a Match. Participants are identified by their position.
struct Outcome: Equatable, Sendable {
    var scores: [Int]
    var isFinished: Bool
    /// Empty while the Match is in progress. More than one on a shared tie.
    var winners: [Int]

    static func inProgress(_ scores: [Int]) -> Outcome {
        Outcome(scores: scores, isFinished: false, winners: [])
    }

    /// Each Participant's position, best first, for the end screen and the History (SPEC §5.4,
    /// §5.5). Ties share the position and the next one skips: scores [30, 50, 50, 10] give
    /// [3, 1, 1, 4]. Pass `lowerIsBetter` for Games where the lowest score wins.
    func positions(lowerIsBetter: Bool = false) -> [Int] {
        scores.map { score in
            1 + scores.filter { lowerIsBetter ? $0 < score : $0 > score }.count
        }
    }

    /// "1.º", "2.º"…
    static func ordinal(_ position: Int) -> String {
        "\(position).º"
    }

    /// The Participants in the lead: everyone with the highest score.
    static func leaders(_ scores: [Int]) -> [Int] {
        guard let highest = scores.max() else { return [] }
        return scores.indices.filter { scores[$0] == highest }
    }
}
