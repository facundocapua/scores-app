import Testing
@testable import Porotos

struct ChangeSummaryTests {
    private let teams = ["Nosotros", "Ellos"]
    private let players = ["Ana", "Beto"]

    @Test func trucoNamesThePointAndTheTeam() {
        var log = EntryLog<Truco.Entry>()
        #expect(ChangeSummary.truco(log.lastChange, names: teams) == nil)

        log.add(.init(team: 1, points: 1))
        #expect(ChangeSummary.truco(log.lastChange, names: teams) == "+1 Ellos")
        log.add(.init(team: 0, points: -1))
        #expect(ChangeSummary.truco(log.lastChange, names: teams) == "−1 Nosotros")
        #expect(log.changeCount == 2)

        log.undo()
        #expect(ChangeSummary.truco(log.lastChange, names: teams) == "+1 Ellos")
        #expect(log.changeCount == 1)
    }

    @Test func trucoUsesRenamedTeams() {
        var log = EntryLog<Truco.Entry>()
        log.add(.init(team: 0, points: 1))
        #expect(ChangeSummary.truco(log.lastChange, names: ["Los pibes", "Ellos"]) == "+1 Los pibes")
    }

    @Test func generalaNamesTheCellAndWhatHappenedToIt() {
        var log = EntryLog<Generala.Entry>()
        log.add(.init(participant: 0, category: .fullHouse, mark: .points(30), served: false))
        #expect(ChangeSummary.generala(log.lastChange, names: players) == "Full de Ana")

        log.add(.init(participant: 1, category: .fours, mark: .scratched, served: false))
        #expect(ChangeSummary.generala(log.lastChange, names: players) == "Al 4 de Beto tachado")

        log.edit(at: 0, with: .init(participant: 0, category: .fullHouse, mark: .points(35), served: true))
        #expect(ChangeSummary.generala(log.lastChange, names: players) == "Full de Ana corregido")

        log.remove(at: 1)
        #expect(ChangeSummary.generala(log.lastChange, names: players) == "Al 4 de Beto borrado")
    }

    @Test func burakoCountsHandsFromOne() {
        var log = EntryLog<Burako.Hand>()
        var hand = Burako.Hand(participantCount: 2)
        hand.lines[0].cleanCanastas = 1
        log.add(hand)
        log.add(hand)
        #expect(ChangeSummary.burako(log.lastChange) == "Mano 2")

        hand.lines[0].dirtyCanastas = 1
        log.edit(at: 0, with: hand)
        #expect(ChangeSummary.burako(log.lastChange) == "Mano 1 corregida")
    }

    @Test func aReorderIsNamedInEveryGame() {
        var log = EntryLog<Truco.Entry>()
        log.add(.init(team: 0, points: 1))
        log.reorder([1, 0], rolling: nil) { entry, _ in entry }
        #expect(ChangeSummary.truco(log.lastChange, names: teams) == "Cambio de orden")
        #expect(log.lastChange == .reordered)
    }
}
