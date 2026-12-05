import Foundation

extension HistoryEntry {
    /// An entry from plain values, without a stored Match (the share card and its tests).
    init(
        id: UUID, kind: GameKind, startedAt: Date, finishedAt: Date, endedEarly: Bool,
        participants: [Participant], detail: Detail
    ) {
        self.id = id
        self.kind = kind
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.endedEarly = endedEarly
        self.participants = participants
        self.detail = detail
    }
}
