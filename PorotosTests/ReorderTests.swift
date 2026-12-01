import Foundation
import SwiftData
import Testing
@testable import Porotos

@MainActor
struct ReorderTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try Store.container(inMemory: true)
    }

    private func generala(_ names: [String] = ["Ana", "Beto", "Caro"]) throws -> Match {
        let players = names.map { Player(name: $0) }
        players.forEach { context.insert($0) }
        return try Match.create(Generala.self, variant: .standard, participants: players.map { .player($0) }, in: context)
    }

    private func place(_ points: Int, _ category: Generala.Category, of participant: Int, in match: Match) throws {
        try match.modify(Generala.self) { Generala.place(.points(points), in: category, of: participant, log: &$0) }
    }

    private func turnName(_ match: Match) throws -> String? {
        let log = try match.log(Generala.self)
        return Generala.turn(participantCount: match.participants.count, log: log)
            .map { match.orderedParticipants[$0].name }
    }

    private func total(_ name: String, in match: Match) throws -> Int {
        let index = match.orderedParticipants.firstIndex { $0.name == name }!
        return try match.outcome(Generala.self).scores[index]
    }

    @Test func everyPlayerKeepsTheirEntries() throws {
        let match = try generala()
        try place(10, .ones, of: 0, in: match)
        try place(20, .twos, of: 1, in: match)
        try place(30, .fullHouse, of: 2, in: match)

        try match.reorder(Generala.self, order: [2, 0, 1])

        #expect(match.orderedParticipants.map(\.name) == ["Caro", "Ana", "Beto"])
        #expect(try match.outcome(Generala.self).scores == [30, 10, 20])
        #expect(try total("Ana", in: match) == 10)
    }

    @Test func theTurnDoesNotJump() throws {
        let match = try generala()
        try place(10, .ones, of: 0, in: match)   // Ana scored; now Beto rolls
        #expect(try turnName(match) == "Beto")

        try match.reorder(Generala.self, order: [2, 1, 0]) // Caro, Beto, Ana
        #expect(try turnName(match) == "Beto")

        // Beto scores; the Turn follows the new order: Ana comes after Beto.
        try place(5, .twos, of: 1, in: match)
        #expect(try turnName(match) == "Ana")
        try place(5, .threes, of: 0, in: match) // Caro scores out of turn
        #expect(try turnName(match) == "Ana")
    }

    @Test func theTurnDoesNotJumpAtTheStartEither() throws {
        let match = try generala()
        try match.reorder(Generala.self, order: [1, 2, 0])
        #expect(try turnName(match) == "Ana")
    }

    @Test func undoRestoresTheOrderTheEntriesAndTheTurn() throws {
        let match = try generala()
        try place(10, .ones, of: 0, in: match)
        try place(20, .twos, of: 1, in: match)
        let before = try match.log(Generala.self).entries
        #expect(try turnName(match) == "Caro")

        try match.reorder(Generala.self, order: [2, 0, 1])
        #expect(match.canUndo(Generala.self))
        try match.undo(Generala.self)

        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto", "Caro"])
        #expect(try match.log(Generala.self).entries == before)
        #expect(try turnName(match) == "Caro")
        #expect(try match.log(Generala.self).anchor == nil)
    }

    @Test func undoingAfterAReorderRevertsOnlyTheLastChange() throws {
        let match = try generala()
        try place(10, .ones, of: 0, in: match)
        try match.reorder(Generala.self, order: [1, 0, 2])
        try place(7, .twos, of: 2, in: match)

        try match.undo(Generala.self) // the cell
        #expect(match.orderedParticipants.map(\.name) == ["Beto", "Ana", "Caro"])
        try match.undo(Generala.self) // the reorder
        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto", "Caro"])
        #expect(try total("Ana", in: match) == 10)
    }

    @Test func twoReordersInARow() throws {
        let match = try generala()
        try place(10, .ones, of: 0, in: match)
        try match.reorder(Generala.self, order: [1, 2, 0])
        try match.reorder(Generala.self, order: [2, 0, 1])

        #expect(try total("Ana", in: match) == 10)
        #expect(try turnName(match) == "Beto")
        try match.undo(Generala.self)
        #expect(match.orderedParticipants.map(\.name) == ["Beto", "Caro", "Ana"])
        try match.undo(Generala.self)
        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto", "Caro"])
    }

    @Test func aFinishedMatchCannotBeReordered() throws {
        let match = try generala(["Ana", "Beto"])
        try match.endEarly()
        #expect(!match.canReorder)
        try match.reorder(Generala.self, order: [1, 0])
        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto"])
    }

    @Test func aFinishedMatchShowsTheFinalOrderInTheHistory() throws {
        let match = try generala(["Ana", "Beto"])
        try match.reorder(Generala.self, order: [1, 0])
        try place(50, .generala, of: 1, in: match)
        try match.endEarly()

        let entry = try #require(HistoryEntry(match))
        #expect(entry.participants.map(\.name) == ["Beto", "Ana"])
        #expect(entry.participants.map(\.score) == [0, 50])
    }

    // MARK: - Burako

    private func burako() throws -> Match {
        let players = ["Ana", "Beto", "Caro"].map { Player(name: $0) }
        players.forEach { context.insert($0) }
        return try Match.create(Burako.self, variant: Burako.standardVariant, participants: players.map { .player($0) }, in: context)
    }

    private func hand(_ tiles: [Int]) -> Burako.Hand {
        var hand = Burako.Hand(participantCount: tiles.count)
        for (index, value) in tiles.enumerated() { hand.lines[index].tilesMelded = value }
        return hand
    }

    @Test func burakoTotalsFollowThePlayers() throws {
        let match = try burako()
        try match.modify(Burako.self) { $0.add(hand([100, 200, 300])) }
        let before = try match.outcome(Burako.self).scores

        try match.reorder(Burako.self, order: [2, 0, 1])

        #expect(match.orderedParticipants.map(\.name) == ["Caro", "Ana", "Beto"])
        #expect(try match.outcome(Burako.self).scores == [before[2], before[0], before[1]])

        try match.undo(Burako.self)
        #expect(try match.outcome(Burako.self).scores == before)
        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto", "Caro"])
    }

    @Test func burakoDraftFollowsThePlayers() throws {
        let match = try burako()
        try match.saveDraft(Burako.Draft(hand: hand([1, 2, 3]), participant: 2))

        try match.reorder(Burako.self, order: [2, 0, 1])
        let draft = try #require(try match.draft(Burako.Draft.self))
        #expect(draft.hand.lines.map(\.tilesMelded) == [3, 1, 2])
        #expect(draft.participant == 0)

        try match.undo(Burako.self)
        let back = try #require(try match.draft(Burako.Draft.self))
        #expect(back.hand.lines.map(\.tilesMelded) == [1, 2, 3])
        #expect(back.participant == 2)
    }

    // MARK: - Stored data

    @Test func aLogStoredBeforeReordersExistedStillLoads() throws {
        var old = EntryLog<Int>()
        old.add(5)
        // The JSON of a log has no `anchor` key before reorders existed.
        var object = try #require(JSONSerialization.jsonObject(with: Coding.encode(old)) as? [String: Any])
        object["anchor"] = nil
        let data = try JSONSerialization.data(withJSONObject: object)

        let log = try Coding.decode(EntryLog<Int>.self, from: data)
        #expect(log.entries == [5])
        #expect(log.anchor == nil)
        #expect(log.canUndo)
    }
}
