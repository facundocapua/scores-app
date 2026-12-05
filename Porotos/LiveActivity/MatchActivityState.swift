import Foundation

/// The pure mapping from a Match to what its Live Activity shows. It knows nothing about
/// ActivityKit, so it is tested on its own.
enum MatchActivityState {
    typealias State = MatchActivityAttributes.ContentState

    /// A Match has at most 6 Participants (SPEC §3.2).
    static let maxRows = 6
    /// Names are cut here: a Lock Screen row has room for about 12 characters.
    static let maxNameLength = 12

    /// `nil` if the Game isn't registered or the Match can't be read.
    static func make(_ match: Match) -> State? {
        guard let kind = match.kind,
              let rules = GameCatalog.rules(for: kind),
              let outcome = try? match.outcome(using: rules)
        else { return nil }
        let names = match.orderedParticipants.map(\.name)
        guard names.count == outcome.scores.count else { return nil }
        return make(
            kind: kind,
            title: title(of: match),
            names: names,
            scores: outcome.scores,
            turn: turn(of: match, participantCount: names.count)
        )
    }

    static func make(kind: GameKind, title: String, names: [String], scores: [Int], turn: Int?) -> State {
        let shown = Array(zip(names, scores).prefix(maxRows))
        let shortNames = shown.map { shortName($0.0) }
        let shownScores = shown.map(\.1)
        let leaders = leaders(of: shownScores)
        let text: (Int) -> String = { kind == .burako ? Burako.grouped($0) : "\($0)" }
        return State(
            title: title,
            rows: zip(shortNames, shownScores).map { .init(name: $0, score: text($1)) },
            leaders: leaders,
            turn: turn.flatMap { shown.indices.contains($0) ? $0 : nil },
            headline: headline(names: shortNames, scores: shownScores, leaders: leaders, text: text)
        )
    }

    /// Keeps the start of a long name and marks the cut with an ellipsis.
    static func shortName(_ name: String, limit: Int = maxNameLength) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard trimmed.count > limit else { return trimmed }
        return trimmed.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// Who is in the lead. Nobody when everybody is tied (or everybody is at 0).
    static func leaders(of scores: [Int]) -> [Int] {
        guard scores.count > 1, Set(scores).count > 1 else { return [] }
        return Outcome.leaders(scores)
    }

    static func title(of match: Match) -> String {
        switch match.kind {
        case nil:
            return ""
        case .truco:
            guard let variant = try? match.variant(Truco.self) else { return "Truco" }
            return "Truco a \(variant.target)"
        case .generala:
            return "Generala"
        case .burako:
            guard let variant = try? match.variant(Burako.self) else { return "Burako" }
            return "Burako a \(Burako.grouped(variant.target))"
        }
    }

    // MARK: - Private

    private static func turn(of match: Match, participantCount: Int) -> Int? {
        guard match.kind == .generala, let log = try? match.log(Generala.self) else { return nil }
        return Generala.turn(participantCount: participantCount, log: log)
    }

    /// Same wording as the In progress row on Home.
    private static func headline(
        names: [String],
        scores: [Int],
        leaders: [Int],
        text: (Int) -> String
    ) -> String {
        let top = text(scores.max() ?? 0)
        guard scores.contains(where: { $0 != 0 }) else { return "Recién empieza" }
        switch leaders.count {
        case 0: return "Empate en \(top)"
        case 1: return "Lidera \(names[leaders[0]]) · \(top)"
        case 2: return "Empatan \(names[leaders[0]]) y \(names[leaders[1]]) · \(top)"
        default: return "Empatan \(leaders.count) jugadores · \(top)"
        }
    }
}
