import Foundation
import Testing
import UIKit
@testable import Porotos

@MainActor
struct ShareCardTests {
    private func entry(
        _ kind: GameKind, names: [String], scores: [Int], early: Bool = false
    ) -> HistoryEntry {
        let highest = scores.max() ?? 0
        let detail: HistoryEntry.Detail = switch kind {
        case .truco: .truco(.to30)
        case .generala: .generala(.standard, entries: [])
        case .burako: .burako(Burako.Variant(target: 3000, muerto: .addsAndSubtracts), handCount: 3)
        }
        return HistoryEntry(
            id: UUID(), kind: kind, startedAt: Date(timeIntervalSince1970: 1_796_000_000),
            finishedAt: Date(timeIntervalSince1970: 1_796_003_600), endedEarly: early,
            participants: names.indices.map { index in
                HistoryEntry.Participant(
                    index: index, name: names[index], players: [], isTeam: false, score: scores[index],
                    position: scores.filter { $0 > scores[index] }.count + 1,
                    isWinner: scores[index] == highest
                )
            },
            detail: detail
        )
    }

    @Test func twoParticipantsMessage() {
        let e = entry(.truco, names: ["Nosotros", "Ellos"], scores: [30, 22])
        #expect(ShareCardText.title(e) == "Truco a 30")
        #expect(ShareCardText.resultLine(e) == "Ganó Nosotros 30 a 22")
        #expect(ShareCardText.message(e).hasPrefix("Truco a 30 · Ganó Nosotros 30 a 22 · "))
        #expect(ShareCardText.headline(e) == "¡Ganaron Nosotros!")
    }

    @Test func winnerLeadsEvenIfTheyPlayedSecond() {
        let e = entry(.truco, names: ["Nosotros", "Ellos"], scores: [22, 30])
        #expect(ShareCardText.resultLine(e) == "Ganó Ellos 30 a 22")
    }

    @Test func tieMessage() {
        let e = entry(.truco, names: ["Nosotros", "Ellos"], scores: [30, 30])
        #expect(ShareCardText.resultLine(e) == "Empate 30 a 30")
        #expect(ShareCardText.headline(e) == "Empate")
    }

    @Test func manyParticipantsMessage() {
        let e = entry(.generala, names: ["Ana", "Beto", "Cami"], scores: [120, 90, 70])
        #expect(ShareCardText.title(e) == "Generala")
        #expect(ShareCardText.resultLine(e) == "Ganó Ana con 120 · Beto 90 · Cami 70")
        #expect(ShareCardText.headline(e) == "Ganó Ana")
    }

    @Test func tieAmongMany() {
        let e = entry(.generala, names: ["Ana", "Beto", "Cami"], scores: [120, 120, 70])
        #expect(ShareCardText.resultLine(e) == "Empate entre Ana y Beto con 120 · Cami 70")
    }

    @Test func burakoTitleAndEarlyEnd() {
        let e = entry(.burako, names: ["Ana", "Beto"], scores: [3100, 2500], early: true)
        #expect(ShareCardText.title(e) == "Burako a 3.000")
        #expect(ShareCardText.message(e).contains("Terminada antes"))
    }

    @Test(arguments: [GameKind.truco, .generala, .burako])
    func rendersAnImageOfTheExpectedSize(kind: GameKind) throws {
        let e = entry(
            kind, names: ["Ana", "Beto", "Cami", "Dani", "Eli", "Fer"],
            scores: [120, 90, 70, 60, 50, 40]
        )
        let image = try #require(ShareCardRenderer.image(for: e))
        #expect(image.size == ShareCardView.size)
        #expect(Int(image.size.width * image.scale) == 1080)
        #expect(Int(image.size.height * image.scale) == 1350)
        let data = try #require(ShareCardRenderer.png(for: e))
        #expect(!data.isEmpty)
    }
}
