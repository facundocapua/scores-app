import Foundation
import SwiftData

/// A Finished Match reduced to what the statistics need: who sat where and who won
/// (SPEC §5.6). Plain values, so the statistics are a pure function over them.
struct MatchRecord: Equatable {
    var kind: GameKind
    var finishedAt: Date
    /// The Players of each Participant, in order. A Team lists all its Players. A deleted
    /// Player has no id and doesn't appear.
    var participants: [[UUID]]
    /// The indexes of the winning Participants. More than one on a shared tie.
    var winners: [Int]

    /// `nil` if the Match isn't finished or can't be read.
    init?(_ match: Match) {
        guard match.status == .finished,
              let matchKind = match.kind,
              let rules = GameCatalog.rules(for: matchKind),
              let outcome = try? match.outcome(using: rules)
        else { return nil }
        let ordered = match.orderedParticipants
        guard ordered.count == outcome.scores.count else { return nil }
        kind = matchKind
        finishedAt = History.endDate(match)
        participants = ordered.map { $0.seats.compactMap { $0.player?.id } }
        winners = outcome.winners
    }

    init(kind: GameKind, finishedAt: Date, participants: [[UUID]], winners: [Int]) {
        self.kind = kind
        self.finishedAt = finishedAt
        self.participants = participants
        self.winners = winners
    }
}

/// A Player's tally in a set of Matches.
struct PlayerRecord: Equatable {
    var played = 0
    /// Matches won alone. A shared tie is not a win.
    var won = 0
    var tied = 0

    var lost: Int { played - won - tied }

    /// Wins over matches played, from 0 to 1. `nil` with no matches.
    var winRate: Double? {
        played == 0 ? nil : Double(won) / Double(played)
    }
}

/// How two Players did against each other, from the first one's side.
struct HeadToHead: Equatable {
    /// Matches where they sat at different Participants (not as partners).
    var meetings = 0
    var wins = 0
    var losses = 0
}

/// What each Player has done in the Finished Matches (SPEC §5.6). Never stored: it is computed
/// from the Matches, like every score (ADR 0001).
struct PlayerStats: Equatable {
    var overall = PlayerRecord()
    var byGame: [GameKind: PlayerRecord] = [:]
    /// Consecutive wins ending at the latest Match.
    var currentStreak = 0
    var bestStreak = 0
    var lastPlayed: Date?
    /// Against each other Player they faced.
    var headToHead: [UUID: HeadToHead] = [:]

    static let empty = PlayerStats()

    func record(for kind: GameKind) -> PlayerRecord {
        byGame[kind] ?? PlayerRecord()
    }

    fileprivate enum Result { case win, tie, loss }

    /// The statistics of every Player who appears in `records`.
    ///
    /// Rules (documented in SPEC §5.6):
    /// - A Player plays a Match if they sat at one of its Participants; a Team's win is each
    ///   member's win.
    /// - A Match that Ended early counts like any other: the Participants in the lead are its
    ///   Winners. Discarded Matches are deleted and Matches in progress are not Finished, so
    ///   neither is in `records`.
    /// - A shared tie counts as played, not as won, and ends a winning streak.
    /// - Streaks run over every Game, ordered by when the Matches finished.
    /// - Head-to-head counts only Matches where the two sat at different Participants, and
    ///   only when exactly one of the two won.
    static func compute(_ records: [MatchRecord]) -> [UUID: PlayerStats] {
        var all: [UUID: PlayerStats] = [:]
        var running: [UUID: Int] = [:]
        for match in records.sorted(by: { $0.finishedAt < $1.finishedAt }) {
            let isTie = match.winners.count > 1
            func result(of index: Int) -> Result {
                guard match.winners.contains(index) else { return .loss }
                return isTie ? .tie : .win
            }
            for (index, ids) in match.participants.enumerated() {
                let outcome = result(of: index)
                for id in ids {
                    var stats = all[id] ?? PlayerStats()
                    stats.overall.add(outcome)
                    stats.byGame[match.kind, default: PlayerRecord()].add(outcome)
                    stats.lastPlayed = max(stats.lastPlayed ?? match.finishedAt, match.finishedAt)
                    running[id] = outcome == .win ? (running[id] ?? 0) + 1 : 0
                    stats.currentStreak = running[id] ?? 0
                    stats.bestStreak = max(stats.bestStreak, stats.currentStreak)
                    all[id] = stats
                }
            }
            for (a, idsA) in match.participants.enumerated() {
                for (b, idsB) in match.participants.enumerated() where a != b {
                    let mine = result(of: a), theirs = result(of: b)
                    for player in idsA {
                        for rival in idsB where rival != player {
                            var versus = all[player]?.headToHead[rival] ?? HeadToHead()
                            versus.meetings += 1
                            if mine == .win && theirs != .win { versus.wins += 1 }
                            if theirs == .win && mine != .win { versus.losses += 1 }
                            all[player]?.headToHead[rival] = versus
                        }
                    }
                }
            }
        }
        return all
    }
}

private extension PlayerRecord {
    mutating func add(_ result: PlayerStats.Result) {
        played += 1
        switch result {
        case .win: won += 1
        case .tie: tied += 1
        case .loss: break
        }
    }
}

extension PlayerStats {
    /// Reads every Finished Match once. Meant to run when a screen appears, not on each render.
    @MainActor
    static func load(in context: ModelContext) -> [UUID: PlayerStats] {
        let finished = MatchStatus.finished.rawValue
        let descriptor = FetchDescriptor<Match>(predicate: #Predicate { $0.statusRaw == finished })
        let matches = (try? context.fetch(descriptor)) ?? []
        return compute(matches.compactMap(MatchRecord.init))
    }

    // MARK: - Texts

    /// "12 partidas · 7 ganadas", or "Sin partidas todavía".
    var summary: String {
        guard overall.played > 0 else { return "Sin partidas todavía" }
        let played = overall.played == 1 ? "1 partida" : "\(overall.played) partidas"
        let won = overall.won == 1 ? "1 ganada" : "\(overall.won) ganadas"
        return "\(played) · \(won)"
    }

    /// "58 %".
    static func percent(_ rate: Double?) -> String {
        guard let rate else { return "–" }
        return "\(Int((rate * 100).rounded())) %"
    }
}
