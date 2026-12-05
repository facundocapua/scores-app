import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Porotos

@MainActor
struct LiveActivityTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try Store.container(inMemory: true)
    }

    private func make(_ kind: GameKind = .truco, names: [String], scores: [Int], turn: Int? = nil) -> MatchActivityState.State {
        MatchActivityState.make(kind: kind, title: "T", names: names, scores: scores, turn: turn)
    }

    private func drafts(_ names: [String]) -> [ParticipantDraft] {
        names.map { name in
            let player = Player(name: name)
            context.insert(player)
            return .player(player)
        }
    }

    // MARK: - Mapping

    @Test func twoTeamsKeepTheirScoresAndTheLeader() {
        let state = make(names: ["Nosotros", "Ellos"], scores: [17, 12])
        #expect(state.rows.map(\.score) == ["17", "12"])
        #expect(state.leaders == [0])
        #expect(state.headline == "Lidera Nosotros · 17")
        #expect(state.usesList)
    }

    @Test func nobodyLeadsOnATieOrAtZero() {
        #expect(make(names: ["A", "B"], scores: [0, 0]).leaders.isEmpty)
        #expect(make(names: ["A", "B"], scores: [0, 0]).headline == "Recién empieza")
        let tie = make(names: ["A", "B"], scores: [5, 5])
        #expect(tie.leaders.isEmpty)
        #expect(tie.headline == "Empate en 5")
    }

    @Test func aTieForTheLeadNamesBoth() {
        let state = make(names: ["Ana", "Beto", "Cami"], scores: [30, 30, 10])
        #expect(state.leaders == [0, 1])
        #expect(state.headline == "Empatan Ana y Beto · 30")
        #expect(state.othersCount == nil)
    }

    @Test func sixLongNamesGoCompactWithTheLeaderAndTheRest() {
        let names = (1...6).map { "Participante número \($0)" }
        let state = make(names: names, scores: [10, 50, 20, 30, 40, 0])
        #expect(state.rows.count == 6)
        #expect(!state.usesList)
        #expect(state.rows.allSatisfy { $0.name.count <= MatchActivityState.maxNameLength })
        #expect(state.leaders == [1])
        #expect(state.othersCount == 5)
        #expect(state.headline.hasPrefix("Lidera Participant"))
    }

    @Test func moreThanSixAreCutAtSix() {
        let state = make(names: (1...8).map { "P\($0)" }, scores: Array(1...8))
        #expect(state.rows.count == 6)
        #expect(state.leaders == [5])
    }

    @Test func namesAreTruncatedWithAnEllipsis() {
        #expect(MatchActivityState.shortName("Ana") == "Ana")
        #expect(MatchActivityState.shortName("  Ana  ") == "Ana")
        #expect(MatchActivityState.shortName("Maximiliano José") == "Maximiliano…")
        #expect(MatchActivityState.shortName("Maximiliano José").count == 12)
        #expect(MatchActivityState.shortName("Ana María Josefina", limit: 5) == "Ana…")
    }

    @Test func burakoScoresAreGrouped() {
        let state = make(.burako, names: ["Ana", "Beto"], scores: [1240, -50])
        #expect(state.rows.map(\.score) == ["1.240", "-50"])
        #expect(state.headline == "Lidera Ana · 1.240")
    }

    @Test func turnIsKeptOnlyWhenItPointsAtAShownRow() {
        #expect(make(.generala, names: ["Ana", "Beto"], scores: [0, 0], turn: 1).turnName == "Beto")
        #expect(make(.generala, names: ["Ana", "Beto"], scores: [0, 0], turn: nil).turnName == nil)
        #expect(make(.generala, names: ["Ana", "Beto"], scores: [0, 0], turn: 9).turn == nil)
    }

    @Test func stateRoundTripsThroughCodable() throws {
        let state = make(names: ["Ana", "Beto"], scores: [3, 4])
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(MatchActivityState.State.self, from: data) == state)
    }

    // MARK: - From a Match

    @Test func trucoMatchFollowsEntriesAndUndo() throws {
        let match = try Match.create(Truco.self, variant: .to30, participants: Truco.initialParticipants, in: context)
        #expect(MatchActivityState.make(match)?.title == "Truco a 30")
        try match.modify(Truco.self) { $0.add(.init(team: 1, points: 3)) }
        #expect(MatchActivityState.make(match)?.rows.map(\.score) == ["0", "3"])
        try match.undo(Truco.self)
        #expect(MatchActivityState.make(match)?.rows.map(\.score) == ["0", "0"])
    }

    @Test func burakoTitleShowsTheTarget() throws {
        let match = try Match.create(
            Burako.self, variant: Burako.standardVariant, participants: drafts(["Ana", "Beto"]), in: context
        )
        let title = MatchActivityState.make(match)?.title
        #expect(title == "Burako a \(Burako.grouped(Burako.standardVariant.target))")
    }

    @Test func generalaStateHasTheTurn() throws {
        let match = try Match.create(
            Generala.self, variant: Generala.standardVariant, participants: drafts(["Ana", "Beto", "Cami"]), in: context
        )
        #expect(MatchActivityState.make(match)?.turnName == "Ana")
        try match.modify(Generala.self) {
            Generala.place(.points(5), in: .ones, of: 0, log: &$0)
        }
        #expect(MatchActivityState.make(match)?.turnName == "Beto")
    }

    // MARK: - Lifecycle decision

    @Test func activityFollowsTheStatusOfTheMatchOnScreen() {
        typealias Policy = LiveActivityPolicy
        func action(_ status: MatchStatus?, _ hasActivity: Bool) -> Policy.Action {
            Policy.action(screenVisible: true, phase: .active, status: status, hasActivity: hasActivity)
        }
        #expect(action(.inProgress, false) == .start)
        #expect(action(.inProgress, true) == .update)
        #expect(action(.finished, true) == .end)
        #expect(action(nil, true) == .end)
        #expect(action(.finished, false) == .nothing)
        #expect(action(nil, false) == .nothing)
    }

    @Test func leavingTheMatchScreenEndsTheActivity() {
        for status in [MatchStatus.inProgress, .finished, nil] {
            #expect(LiveActivityPolicy.action(
                screenVisible: false, phase: .active, status: status, hasActivity: true) == .end)
            // On Home with Matches In progress and no activity: nothing starts.
            #expect(LiveActivityPolicy.action(
                screenVisible: false, phase: .active, status: status, hasActivity: false) == .nothing)
        }
    }

    @Test func lockingOrBackgroundingWhileOnTheMatchKeepsTheActivity() {
        for phase in [ScenePhase.inactive, .background] {
            #expect(LiveActivityPolicy.action(
                screenVisible: true, phase: phase, status: .inProgress, hasActivity: true) == .update)
            // A screen that vanishes while the app is not active is not "the user left":
            // it waits for the app to be active again.
            #expect(LiveActivityPolicy.action(
                screenVisible: false, phase: phase, status: .inProgress, hasActivity: true) == .nothing)
        }
        #expect(LiveActivityPolicy.action(
            screenVisible: false, phase: .active, status: .inProgress, hasActivity: true) == .end)
    }

    @Test func staleDateIsAFewHours() {
        #expect(LiveActivityPolicy.staleInterval >= 3 * 3600)
        #expect(LiveActivityPolicy.staleInterval <= 8 * 3600)
    }
}
