import Foundation
import SwiftData

/// The Players of an earlier Match, for "Repetir una partida" on the New Match screen
/// (SPEC §5.2). Deleted Players are left out.
struct RecentLineup: Equatable {
    /// One block with every Player in order (Generala, individual Burako), or one per Team.
    var blocks: [[Player]]
    /// The Team names, `nil` for a single Player.
    var teamNames: [String?]
    var date: Date

    var isTeams: Bool { teamNames.contains { $0 != nil } }
}

extension Match {
    /// The latest Matches of a Game, the most recent first, in or out of progress.
    static func recentLineups(_ kind: GameKind, in context: ModelContext, limit: Int = 12) throws -> [RecentLineup] {
        let raw = kind.rawValue
        var descriptor = FetchDescriptor<Match>(
            predicate: #Predicate { $0.kindRaw == raw },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor).map { match in
            let participants = match.orderedParticipants
            let teams = participants.contains { $0.teamName != nil }
            let perParticipant = participants.map { $0.orderedSeats.compactMap(\.player) }
            return RecentLineup(
                blocks: teams ? perParticipant : [perParticipant.flatMap { $0 }],
                teamNames: participants.map(\.teamName),
                date: match.startedAt
            )
        }
    }
}
