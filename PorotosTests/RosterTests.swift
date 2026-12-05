import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Porotos

/// A random generator that repeats a seed, to make shuffles reproducible.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

struct LineupListTests {
    private func list(_ items: [String] = [], capacity: Int = 4) -> Lineup<String> {
        .list(items, capacity: capacity)
    }

    @Test func reorderFollowsTheOnMoveConvention() {
        var lineup = list(["A", "B", "C", "D"])
        lineup.reorder(block: 0, fromOffsets: IndexSet(integer: 3), toOffset: 0)
        #expect(lineup.all == ["D", "A", "B", "C"])
        lineup.reorder(block: 0, fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(lineup.all == ["A", "B", "D", "C"])
        lineup.reorder(block: 5, fromOffsets: IndexSet(integer: 0), toOffset: 1)
        #expect(lineup.all == ["A", "B", "D", "C"])
    }

    @Test func reorderOnlyTouchesItsOwnBlock() {
        var lineup = Lineup(blocks: [["A", "B"], ["C", "D"]], capacity: 2)
        lineup.reorder(block: 1, fromOffsets: IndexSet(integer: 1), toOffset: 0)
        #expect(lineup.blocks == [["A", "B"], ["D", "C"]])
    }

    @Test func tappingSeatsAtTheEndAndTapsAgainRemove() {
        var lineup = list(["Fer"])
        lineup.toggle("Gabi")
        #expect(lineup.all == ["Fer", "Gabi"])
        #expect(lineup.turn(of: "Gabi") == 2)
        lineup.toggle("Fer")
        #expect(lineup.all == ["Gabi"])
        #expect(lineup.turn(of: "Gabi") == 1)
        #expect(lineup.turn(of: "Fer") == nil)
    }

    @Test func fourPlayersAreSeatedInFourTaps() {
        var lineup = list(capacity: 6)
        for name in ["Fer", "Gabi", "Nico", "Lu"] { lineup.toggle(name) }
        #expect(lineup.all == ["Fer", "Gabi", "Nico", "Lu"])
    }

    @Test func aFullTableTakesNoMore() {
        var lineup = list(["A", "B"], capacity: 2)
        #expect(lineup.isFull)
        let changed1 = lineup.seat("C")
        #expect(!changed1)
        #expect(lineup.all == ["A", "B"])
    }

    @Test func seatingTheSamePlayerTwiceDoesNothing() {
        var lineup = list(["A"])
        let changed2 = lineup.seat("A")
        #expect(!changed2)
        #expect(lineup.count == 1)
    }

    @Test func repeatedAndOverflowingPlayersAreDroppedOnInit() {
        let lineup = Lineup<String>.list(["A", "B", "A", "C"], capacity: 2)
        #expect(lineup.all == ["A", "B"])
    }

    @Test func movingReordersTheList() {
        var lineup = list(["A", "B", "C", "D"])
        lineup.move("A", toBlock: 0, before: "C")
        #expect(lineup.all == ["B", "C", "A", "D"])
        lineup.move("D", toBlock: 0, before: "B")
        #expect(lineup.all == ["D", "B", "C", "A"])
        lineup.move("D", toBlock: 0)
        #expect(lineup.all == ["B", "C", "A", "D"])
    }

    @Test func nudgingMovesOnePlace() {
        var lineup = list(["A", "B", "C"])
        let changed3 = lineup.nudge("B", by: -1)
        #expect(changed3)
        #expect(lineup.all == ["B", "A", "C"])
        let changed4 = lineup.nudge("B", by: -1)
        #expect(!changed4)
        let changed5 = lineup.nudge("B", by: 1)
        #expect(changed5)
        #expect(lineup.all == ["A", "B", "C"])
    }

    @Test func shufflingKeepsTheSamePlayersAndAlwaysChangesTheOrder() {
        for seed in 0..<50 {
            var lineup = list(["A", "B", "C", "D"])
            var generator = SeededGenerator(state: UInt64(seed))
            lineup.shuffle(using: &generator)
            #expect(Set(lineup.all) == ["A", "B", "C", "D"])
            #expect(lineup.all != ["A", "B", "C", "D"])
        }
    }

    @Test func shufflingTwoPlayersSwapsThem() {
        var lineup = list(["A", "B"])
        var generator = SeededGenerator(state: 7)
        lineup.shuffle(using: &generator)
        #expect(lineup.all == ["B", "A"])
    }

    @Test func shufflingIsReproducibleWithTheSameSeed() {
        var first = list(["A", "B", "C", "D"])
        var second = first
        var g1 = SeededGenerator(state: 42)
        var g2 = SeededGenerator(state: 42)
        first.shuffle(using: &g1)
        second.shuffle(using: &g2)
        #expect(first == second)
    }

    @Test func dragAfterShufflingStillWorks() {
        var lineup = list(["A", "B", "C"])
        var generator = SeededGenerator(state: 3)
        lineup.shuffle(using: &generator)
        let last = lineup.all[2]
        lineup.move(last, toBlock: 0, before: lineup.all[0])
        #expect(lineup.all[0] == last)
    }

    @Test func shufflingOnePlayerOrNoneDoesNothing() {
        var lineup = list(["A"])
        lineup.shuffle()
        #expect(lineup.all == ["A"])
        var empty = list()
        empty.shuffle()
        #expect(empty.all.isEmpty)
    }
}

struct LineupTeamsTests {
    private func pairs(_ first: [String] = [], _ second: [String] = []) -> Lineup<String> {
        Lineup(blocks: [first, second], capacity: 2)
    }

    @Test func pairsFillTheFirstFreeSpot() {
        var lineup = pairs()
        for name in ["A", "B", "C", "D"] { lineup.seat(name) }
        #expect(lineup.blocks == [["A", "B"], ["C", "D"]])
        #expect(lineup.isFull)
        let changed6 = lineup.seat("E")
        #expect(!changed6)
    }

    @Test func removingFromTheFirstPairFreesItsSpotForTheNextTap() {
        var lineup = pairs(["A", "B"], ["C", "D"])
        lineup.unseat("A")
        lineup.seat("E")
        #expect(lineup.blocks == [["B", "E"], ["C", "D"]])
    }

    @Test func balancedFillAlternatesBetweenTeams() {
        var lineup = Lineup<String>(blocks: [[], []], capacity: 3, fill: .balanced)
        for name in ["A", "B", "C", "D", "E"] { lineup.seat(name) }
        #expect(lineup.blocks == [["A", "C", "E"], ["B", "D"]])
    }

    @Test func teamsHaveNoTurnNumbers() {
        #expect(pairs(["A"]).turn(of: "A") == nil)
    }

    @Test func draggingToAnotherTeamWithRoomMovesThere() {
        var lineup = pairs(["A", "B"], ["C"])
        let changed7 = lineup.move("A", toBlock: 1)
        #expect(changed7)
        #expect(lineup.blocks == [["B"], ["C", "A"]])
    }

    @Test func draggingOntoAFullTeamSwapsWithTheTarget() {
        var lineup = pairs(["A", "B"], ["C", "D"])
        let changed8 = lineup.move("A", toBlock: 1, before: "D")
        #expect(changed8)
        #expect(lineup.blocks == [["D", "B"], ["C", "A"]])
    }

    @Test func draggingToAFullTeamWithoutATargetDoesNothing() {
        var lineup = pairs(["A", "B"], ["C", "D"])
        let changed9 = lineup.move("A", toBlock: 1)
        #expect(!changed9)
        #expect(lineup.blocks == [["A", "B"], ["C", "D"]])
    }

    @Test func draggingInsideATeamReorders() {
        var lineup = pairs(["A", "B"], [])
        lineup.move("B", toBlock: 0, before: "A")
        #expect(lineup.blocks[0] == ["B", "A"])
    }

    @Test func shufflingDoesNothingWithTeams() {
        var lineup = pairs(["A", "B"], ["C", "D"])
        lineup.shuffle()
        #expect(lineup.blocks == [["A", "B"], ["C", "D"]])
    }

    @Test func switchingBetweenListAndPairsKeepsThePlayers() {
        let list = Lineup<String>.list(["A", "B", "C", "D"], capacity: 4)
        let pairs = list.asPairs()
        #expect(pairs.blocks == [["A", "B"], ["C", "D"]])
        #expect(pairs.asList(capacity: 4).all == ["A", "B", "C", "D"])
        #expect(Lineup<String>.list(["A", "B", "C"], capacity: 4).asPairs().blocks == [["A", "B"], ["C"]])
    }
}

struct RosterRematchTests {
    private let current = [["A", "B", "C"]]

    @Test func skipsTheLineupItOpenedWith() {
        let picks = RosterRematch.picks(recents: [[["A", "B", "C"]], [["B", "A"]]], current: current, blockCount: 1, capacity: 6)
        #expect(picks == [1])
    }

    @Test func sameLineupInAnotherOrderIsADifferentOne() {
        let picks = RosterRematch.picks(recents: [[["C", "B", "A"]]], current: current, blockCount: 1, capacity: 6)
        #expect(picks == [0])
    }

    @Test func offersEachDistinctLineupOnceUpToTheLimit() {
        let recents = [[["A"]], [["A"]], [["B"]], [["C"]], [["D"]]]
        let picks = RosterRematch.picks(recents: recents, current: [[]], blockCount: 1, capacity: 6)
        #expect(picks == [0, 2, 3])
    }

    @Test func skipsEmptyOnesAndOnesThatDontFit() {
        let recents: [[[String]]] = [[[]], [["A", "B", "C", "D", "E"]], [["A", "B"]]]
        let picks = RosterRematch.picks(recents: recents, current: [[]], blockCount: 1, capacity: 4)
        #expect(picks == [2])
    }

    @Test func skipsTheWrongShape() {
        let recents: [[[String]]] = [[["A"], ["B"]], [["A", "B"]]]
        #expect(RosterRematch.picks(recents: recents, current: [[]], blockCount: 1, capacity: 4) == [1])
        #expect(RosterRematch.picks(recents: recents, current: [[], []], blockCount: 2, capacity: 2) == [0])
    }

    @Test func summarizesTheLineup() {
        #expect(RosterRematch.summary(blocks: [["Fer", "Gabi", "Nico"]]) == "Fer, Gabi y Nico")
        #expect(RosterRematch.summary(blocks: [["Fer", "Gabi"], ["Nico", "Lu"]]) == "Fer y Gabi contra Nico y Lu")
        #expect(RosterRematch.summary(blocks: [["Fer"], []]) == "Fer")
    }
}

struct AvatarPaletteTests {
    @Test func theSameNameAlwaysGivesTheSameColor() {
        #expect(AvatarPalette.hex(for: "Fer") == AvatarPalette.hex(for: "Fer"))
        #expect(AvatarPalette.index(for: "Fer") == AvatarPalette.index(for: "fer "))
        #expect(AvatarPalette.index(for: "Ángel") == AvatarPalette.index(for: "angel"))
    }

    @Test func namesSpreadOverThePalette() {
        let names = ["Fer", "Gabi", "Nico", "Lu", "Facu", "Caro", "Beto", "Ana", "Juli", "Mica", "Tomi", "Sofi"]
        let used = Set(names.map(AvatarPalette.index(for:)))
        #expect(used.count >= 5)
    }

    @Test func theInitialIsTheFirstLetterUppercased() {
        #expect(AvatarPalette.initial(of: " fer") == "F")
        #expect(AvatarPalette.initial(of: "Ángel") == "Á")
        #expect(AvatarPalette.initial(of: "") == "?")
    }

    @Test(arguments: AvatarPalette.colors) func whiteInitialsPassAA(hex: UInt32) {
        let ratio = Contrast.ratio(RGB(hex: 0xFFFFFF), RGB(hex: hex))
        #expect(ratio >= Contrast.smallText, "#\(String(hex, radix: 16)): \(ratio)")
    }
}

@MainActor
struct PickerEmptyStateTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try Store.container(inMemory: true)
    }

    private func players(_ names: [String]) throws -> [Player] {
        try names.map { try Player.add(named: $0, in: context) }
    }

    @Test func noSavedPlayersShowsTheFirstTimeState() {
        let options = PlayerPickerOptions(players: [], query: "", excluded: [])
        #expect(options.emptyState == .noPlayers)
    }

    @Test func everyoneSeatedShowsItsState() throws {
        let all = try players(["Fer", "Gabi"])
        let options = PlayerPickerOptions(players: all, query: "", excluded: Set(all.map(\.persistentModelID)))
        #expect(options.emptyState == .everyoneSeated)
    }

    @Test func aSeatedNameShowsThatItIsAlreadyThere() throws {
        let all = try players(["Fer", "Gabi"])
        let options = PlayerPickerOptions(players: all, query: "fer", excluded: Set(all.map(\.persistentModelID)))
        #expect(options.emptyState == .alreadySeated("Fer"))
    }

    @Test func thereIsNoEmptyStateWhileSomeoneCanBePicked() throws {
        let all = try players(["Fer", "Gabi"])
        #expect(PlayerPickerOptions(players: all, query: "", excluded: [all[0].persistentModelID]).emptyState == nil)
    }

    @Test func thereIsNoEmptyStateWhenANewNameCanBeAdded() throws {
        let all = try players(["Fer"])
        let options = PlayerPickerOptions(players: all, query: "Nico", excluded: Set(all.map(\.persistentModelID)))
        #expect(options.nameToAdd == "Nico")
        #expect(options.emptyState == nil)
    }
}

@MainActor
struct RecentLineupTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try Store.container(inMemory: true)
    }

    @Test func listsTheLatestMatchesOfTheGameNewestFirst() throws {
        let fer = try Player.add(named: "Fer", in: context)
        let gabi = try Player.add(named: "Gabi", in: context)
        _ = try Match.create(OtherGame.self, variant: .init(option: true), participants: [.player(fer), .player(gabi)], in: context, date: Date(timeIntervalSince1970: 100))
        _ = try Match.create(OtherGame.self, variant: .init(option: true), participants: [.player(gabi), .player(fer)], in: context, date: Date(timeIntervalSince1970: 200))
        // Another Game's Match is not listed.
        _ = try Match.create(SumGame.self, variant: .init(target: 5), participants: [.team("Nosotros", players: [fer]), .team("Ellos")], in: context, date: Date(timeIntervalSince1970: 300))

        let recents = try Match.recentLineups(.generala, in: context)
        #expect(recents.map { $0.blocks.map { $0.map(\.name) } } == [[["Gabi", "Fer"]], [["Fer", "Gabi"]]])
        #expect(!recents[0].isTeams)
    }

    @Test func keepsTeamsAsBlocks() throws {
        let fer = try Player.add(named: "Fer", in: context)
        let gabi = try Player.add(named: "Gabi", in: context)
        _ = try Match.create(SumGame.self, variant: .init(target: 5), participants: [.team("Nosotros", players: [fer]), .team("Ellos", players: [gabi])], in: context)
        let recent = try #require(try Match.recentLineups(.truco, in: context).first)
        #expect(recent.isTeams)
        #expect(recent.blocks.map { $0.map(\.name) } == [["Fer"], ["Gabi"]])
        #expect(recent.teamNames == ["Nosotros", "Ellos"])
    }

    @Test func leavesOutDeletedPlayers() throws {
        let fer = try Player.add(named: "Fer", in: context)
        let gabi = try Player.add(named: "Gabi", in: context)
        _ = try Match.create(OtherGame.self, variant: .init(option: true), participants: [.player(fer), .player(gabi)], in: context)
        context.delete(gabi)
        try context.save()
        let recent = try #require(try Match.recentLineups(.generala, in: context).first)
        #expect(recent.blocks.map { $0.map(\.name) } == [["Fer"]])
    }
}
