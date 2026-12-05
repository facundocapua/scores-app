import Foundation

/// The words of the share card and of its plain-text fallback, from a `HistoryEntry`. Pure,
/// so the copy is tested without rendering anything.
enum ShareCardText {
    /// "Truco a 30", "Generala", "Burako a 3.000".
    static func title(_ entry: HistoryEntry) -> String {
        switch entry.detail {
        case .truco(let variant): "Truco a \(variant.target)"
        case .generala: "Generala"
        case .burako(let variant, _): "Burako a \(Burako.grouped(variant.target))"
        }
    }

    /// The card's headline, the same wording as the result in the History detail.
    static func headline(_ entry: HistoryEntry) -> String {
        guard entry.winners.count == 1 else { return "Empate" }
        let name = entry.winners[0].name
        switch entry.kind {
        case .truco: return "¡Ganaron \(name)!"
        case .generala: return "Ganó \(name)"
        case .burako: return "¡Ganó \(name)!"
        }
    }

    /// "5 dic".
    static func date(_ entry: HistoryEntry) -> String {
        History.shortDate(entry.finishedAt)
    }

    /// The result in a line, without the Game or the date: "Ganó Nosotros 30 a 22",
    /// "Empate 30 a 30", "Ganó Ana con 120 · Beto 90 · Cami 70".
    static func resultLine(_ entry: HistoryEntry) -> String {
        let ranking = entry.ranking
        if entry.participants.count == 2, let first = ranking.first, let second = ranking.last {
            let scores = "\(first.score) a \(second.score)"
            return entry.isTie ? "Empate \(scores)" : "Ganó \(first.name) \(scores)"
        }
        guard let top = ranking.first else { return "" }
        let lead: String
        let rest: [String]
        if entry.isTie {
            let names = entry.winners.map(\.name).joined(separator: " y ")
            lead = "Empate entre \(names) con \(top.score)"
            rest = ranking.filter { !$0.isWinner }.map { "\($0.name) \($0.score)" }
        } else {
            lead = "Ganó \(top.name) con \(top.score)"
            rest = ranking.dropFirst().map { "\($0.name) \($0.score)" }
        }
        return ([lead] + rest).joined(separator: " · ")
    }

    /// The plain-text fallback: "Truco a 30 · Ganó Nosotros 30 a 22 · 5 dic".
    static func message(_ entry: HistoryEntry) -> String {
        var parts = [title(entry), resultLine(entry)]
        if entry.endedEarly { parts.append("Terminada antes") }
        parts.append(date(entry))
        return parts.joined(separator: " · ")
    }
}
