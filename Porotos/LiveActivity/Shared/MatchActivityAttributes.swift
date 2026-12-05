import ActivityKit
import Foundation

/// The Live Activity of a Match In progress: the score on the Lock Screen and in the Dynamic
/// Island. This file is compiled into both the app and the widget extension, so it knows
/// nothing about the app's model: everything the views need is already plain text.
struct MatchActivityAttributes: ActivityAttributes {
    /// One Participant, as shown. The name is already shortened; the score is already written.
    struct Row: Codable, Hashable {
        var name: String
        var score: String
    }

    struct ContentState: Codable, Hashable {
        /// "Truco a 30", "Generala", "Burako a 3.000". It can change mid-Match (Variant).
        var title: String
        /// In the order they play, at most 6.
        var rows: [Row]
        /// Positions of the Participants in the lead. Empty on a tie of everybody or at 0.
        var leaders: [Int]
        /// Generala only: whose Turn it is.
        var turn: Int?
        /// "Lidera Ana · 120", "Empate en 30", "Recién empieza"...
        var headline: String

        /// Up to this many Participants fit as a list; with more, the compact layout is used.
        static let listLimit = 4

        var usesList: Bool { rows.count <= Self.listLimit }

        var turnName: String? {
            guard let turn, rows.indices.contains(turn) else { return nil }
            return rows[turn].name
        }

        /// For the compact layout: how many others there are besides a single leader
        /// ("y 5 más"). `nil` when nobody leads alone, in which case the headline says it.
        var othersCount: Int? {
            leaders.count == 1 && rows.count > 1 ? rows.count - 1 : nil
        }
    }

    /// "truco", "generala" or "burako": picks the world (colors and display font).
    var kind: String
    var matchID: String
}
