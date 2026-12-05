import Foundation
import SwiftData
import Testing
@testable import Porotos

@MainActor
struct PlayerStatsTests {
    let ana = UUID(), beto = UUID(), caro = UUID(), dani = UUID()

    private func day(_ n: Int) -> Date { Date(timeIntervalSince1970: Double(n) * 86_400) }

    private func record(
        _ kind: GameKind = .generala, day n: Int, _ participants: [[UUID]], winners: [Int]
    ) -> MatchRecord {
        MatchRecord(kind: kind, finishedAt: day(n), participants: participants, winners: winners)
    }

    @Test func countsPlayedAndWonPerGame() {
        let stats = PlayerStats.compute([
            record(.generala, day: 1, [[ana], [beto]], winners: [0]),
            record(.burako, day: 2, [[ana], [beto]], winners: [1]),
            record(.generala, day: 3, [[ana], [beto]], winners: [0]),
        ])
        #expect(stats[ana]?.overall.played == 3)
        #expect(stats[ana]?.overall.won == 2)
        #expect(stats[ana]?.record(for: .generala).won == 2)
        #expect(stats[ana]?.record(for: .burako).won == 0)
        #expect(stats[ana]?.record(for: .truco).played == 0)
        #expect(stats[beto]?.overall.won == 1)
        #expect(abs((stats[ana]?.overall.winRate ?? 0) - 2.0 / 3.0) < 0.0001)
        #expect(stats[ana]?.lastPlayed == day(3))
    }

    @Test func teamWinCountsForEveryMember() {
        let stats = PlayerStats.compute([
            record(.truco, day: 1, [[ana, beto], [caro, dani]], winners: [1]),
        ])
        #expect(stats[caro]?.overall.won == 1)
        #expect(stats[dani]?.overall.won == 1)
        #expect(stats[ana]?.overall.won == 0)
        #expect(stats[ana]?.overall.played == 1)
    }

    @Test func tieIsPlayedNotWonAndBreaksStreak() {
        let stats = PlayerStats.compute([
            record(day: 1, [[ana], [beto]], winners: [0]),
            record(day: 2, [[ana], [beto]], winners: [0, 1]),
            record(day: 3, [[ana], [beto]], winners: [0]),
        ])
        #expect(stats[ana]?.overall.tied == 1)
        #expect(stats[ana]?.overall.won == 2)
        #expect(stats[ana]?.overall.lost == 0)
        #expect(stats[ana]?.bestStreak == 1)
        #expect(stats[ana]?.currentStreak == 1)
        #expect(stats[beto]?.overall.won == 0)
    }

    @Test func streaksFollowFinishDateNotInputOrder() {
        let stats = PlayerStats.compute([
            record(day: 5, [[ana], [beto]], winners: [1]),
            record(day: 1, [[ana], [beto]], winners: [0]),
            record(day: 2, [[ana], [beto]], winners: [0]),
            record(day: 3, [[ana], [beto]], winners: [0]),
        ])
        #expect(stats[ana]?.bestStreak == 3)
        #expect(stats[ana]?.currentStreak == 0)
        #expect(stats[beto]?.currentStreak == 1)
    }

    @Test func headToHeadSkipsPartnersAndShared() {
        let stats = PlayerStats.compute([
            record(.burako, day: 1, [[ana, beto], [caro, dani]], winners: [0]),
            record(day: 2, [[ana], [caro], [beto]], winners: [1]),
            record(day: 3, [[ana], [caro]], winners: [0, 1]),
        ])
        // Ana vs Caro: won the first, lost the second, tied the third.
        #expect(stats[ana]?.headToHead[caro] == HeadToHead(meetings: 3, wins: 1, losses: 1))
        #expect(stats[caro]?.headToHead[ana] == HeadToHead(meetings: 3, wins: 1, losses: 1))
        // Ana and Beto were partners once, then rivals once (Beto lost, Caro won).
        #expect(stats[ana]?.headToHead[beto] == HeadToHead(meetings: 1, wins: 0, losses: 0))
    }

    @Test func emptyAndTexts() {
        #expect(PlayerStats.compute([]).isEmpty)
        #expect(PlayerStats.empty.summary == "Sin partidas todavía")
        let stats = PlayerStats.compute([record(day: 1, [[ana], [beto]], winners: [0])])
        #expect(stats[ana]?.summary == "1 partida · 1 ganada")
        #expect(PlayerStats.percent(0.5833) == "58 %")
        #expect(PlayerStats.percent(nil) == "–")
    }

    @Test func readsFinishedMatchesAndIgnoresTheRest() throws {
        let container = try Store.container(inMemory: true)
        let context = container.mainContext
        let facu = try Player.add(named: "Facu", in: context)
        let caro = try Player.add(named: "Caro", in: context)
        func truco() throws -> Match {
            try Match.create(
                Truco.self, variant: .to15,
                participants: [.team("Nosotros", players: [facu]), .team("Ellos", players: [caro])],
                in: context
            )
        }
        let finished = try truco()
        try finished.modify(Truco.self) { log in
            for _ in 0..<15 { log.add(.init(team: 0, points: 1)) }
        }
        _ = try truco()  // in progress
        let early = try truco()
        try early.modify(Truco.self) { $0.add(.init(team: 1, points: 3)) }
        try early.endEarly()

        let stats = PlayerStats.load(in: context)
        #expect(stats[facu.id]?.overall.played == 2)
        #expect(stats[facu.id]?.overall.won == 1)
        #expect(stats[caro.id]?.overall.won == 1)
    }
}
