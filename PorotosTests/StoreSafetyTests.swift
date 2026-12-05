import Foundation
import SwiftData
import Testing
@testable import Porotos

@MainActor
struct StoreSafetyTests {
    private func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("porotos-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("test.store")
    }

    private func makeDirectory(for url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    // MARK: - Versioned schema

    /// The store shipped to TestFlight was built from a plain `Schema([...])`, with no version
    /// and no migration plan. It has to open, with all its data, in the versioned container.
    @Test func aStoreCreatedWithTheUnversionedSchemaOpensInTheVersionedContainer() throws {
        let url = temporaryURL()
        try makeDirectory(for: url)

        do {
            let old = Schema([Match.self, Participant.self, Seat.self, Player.self])
            let container = try ModelContainer(
                for: old,
                configurations: ModelConfiguration(schema: old, url: url, cloudKitDatabase: .none)
            )
            let context = container.mainContext
            let ana = Player(name: "Ana")
            context.insert(ana)
            let match = try Match.create(
                Generala.self, variant: .standard,
                participants: [.player(ana), .player(Player(name: "Beto"))], in: context
            )
            try match.modify(Generala.self) { Generala.place(.points(10), in: .ones, of: 0, log: &$0) }
            try context.save()
        }

        let reopened = try Store.container(url: url)
        let matches = try reopened.mainContext.fetch(FetchDescriptor<Match>())
        #expect(matches.count == 1)
        let match = try #require(matches.first)
        #expect(match.kind == .generala)
        #expect(try match.log(Generala.self).entries.count == 1)
        #expect(match.orderedParticipants.map(\.name) == ["Ana", "Beto"])
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Player>()).count == 2)
    }

    @Test func theVersionedStoreReopensWithItsData() throws {
        let url = temporaryURL()
        try makeDirectory(for: url)
        do {
            let container = try Store.container(url: url)
            try Match.create(Truco.self, variant: .to30, participants: Truco.initialParticipants, in: container.mainContext)
        }
        let reopened = try Store.container(url: url)
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Match>()).count == 1)
    }

    // MARK: - Store-open fallback

    @Test func anUnreadableStoreIsMovedAsideNotDeletedAndAFreshOneOpens() throws {
        let url = temporaryURL()
        try makeDirectory(for: url)
        let garbage = Data("this is not a database".utf8)
        try garbage.write(to: url)
        let defaults = try #require(UserDefaults(suiteName: "porotos-test-\(UUID().uuidString)"))

        let container = Store.openOrRecover(at: url, defaults: defaults, now: Date(timeIntervalSince1970: 1_000))

        #expect(try container.mainContext.fetch(FetchDescriptor<Match>()).isEmpty)
        let aside = url.deletingLastPathComponent().appendingPathComponent("test.store.unreadable-1000")
        #expect(try Data(contentsOf: aside) == garbage)
        #expect(defaults.bool(forKey: Store.setAsideNoticeKey))
    }

    @Test func aHealthyStoreIsNotTouched() throws {
        let url = temporaryURL()
        try makeDirectory(for: url)
        let defaults = try #require(UserDefaults(suiteName: "porotos-test-\(UUID().uuidString)"))
        do {
            let container = try Store.container(url: url)
            try Match.create(Truco.self, variant: .to30, participants: Truco.initialParticipants, in: container.mainContext)
        }

        let container = Store.openOrRecover(at: url, defaults: defaults)

        #expect(try container.mainContext.fetch(FetchDescriptor<Match>()).count == 1)
        #expect(!defaults.bool(forKey: Store.setAsideNoticeKey))
    }

    // MARK: - Nothing unreadable is overwritten

    /// The container is returned too: the Match needs it alive.
    private func truco() throws -> (Match, ModelContainer) {
        let container = try Store.container(inMemory: true)
        let match = try Match.create(
            Truco.self, variant: .to30, participants: Truco.initialParticipants, in: container.mainContext
        )
        return (match, container)
    }

    @Test func anUnreadableLogIsNotOverwrittenByAChange() throws {
        let (match, container) = try truco()
        withExtendedLifetime(container) {}
        let garbage = Data("not json".utf8)
        match.logData = garbage
        try container.mainContext.save()

        #expect(throws: (any Error).self) { try match.modify(Truco.self) { $0.add(.init(team: 0, points: 1)) } }
        #expect(match.logData == garbage)
        #expect(!match.attempt { try match.undo(Truco.self) })
        #expect(match.logData == garbage)
    }

    @Test func anUnreadableVariantIsNotOverwrittenByChangingIt() throws {
        let (match, container) = try truco()
        withExtendedLifetime(container) {}
        let garbage = Data("not json".utf8)
        match.variantData = garbage
        try container.mainContext.save()

        #expect(throws: (any Error).self) { try match.changeVariant(Truco.self, to: .to15) }
        #expect(match.variantData == garbage)
    }

    @Test func aMatchOfAnUnknownGameIsNeitherGuessedNorEdited() throws {
        let (match, container) = try truco()
        withExtendedLifetime(container) {}
        match.kindRaw = "mus"
        try container.mainContext.save()
        let log = match.logData

        #expect(match.kind == nil)
        #expect(throws: MatchError.unknownGame("mus")) { try match.modify(Truco.self) { $0.add(.init(team: 0, points: 1)) } }
        try match.endEarly()
        #expect(match.status == .inProgress)
        #expect(match.logData == log)
    }

    // MARK: - Save errors

    private struct Failure: Error {}

    @Test func aFailedWriteIsRolledBackAndReported() throws {
        let (match, container) = try truco()
        withExtendedLifetime(container) {}

        let worked = match.attempt {
            match.endedEarly = true
            match.statusRaw = MatchStatus.finished.rawValue
            throw Failure()
        }

        #expect(!worked)
        #expect(match.endedEarly == false)
        #expect(match.status == .inProgress)
        #expect(Feedback.shared.message == Feedback.saveFailed)
    }

    @Test func aWorkingWriteIsKept() throws {
        let (match, container) = try truco()
        withExtendedLifetime(container) {}
        #expect(match.attempt { try match.modify(Truco.self) { $0.add(.init(team: 1, points: 2)) } })
        #expect(try match.outcome(Truco.self).scores == [0, 2])
    }

    // MARK: - Reorder is one save

    private func saveCount(during work: () throws -> Void) rethrows -> Int {
        var count = 0
        let token = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { _ in
            count += 1
        }
        defer { NotificationCenter.default.removeObserver(token) }
        try work()
        return count
    }

    private func burako() throws -> (Match, ModelContainer) {
        let container = try Store.container(inMemory: true)
        let context = container.mainContext
        let players = ["Ana", "Beto", "Caro"].map { Player(name: $0) }
        players.forEach { context.insert($0) }
        let match = try Match.create(
            Burako.self, variant: Burako.standardVariant,
            participants: players.map { .player($0) }, in: context
        )
        var hand = Burako.Hand(participantCount: 3)
        hand.lines[0].cleanCanastas = 1
        try match.modify(Burako.self) { $0.add(hand) }
        try match.saveDraft(Burako.Draft(hand: hand, participant: 2))
        return (match, container)
    }

    @Test func reorderingSavesOnceAndItsUndoToo() throws {
        let (match, container) = try burako()
        defer { withExtendedLifetime(container) {} }
        let before = match.orderedParticipants.map(\.name)

        let reorderSaves = try saveCount { try match.reorder(Burako.self, order: [2, 0, 1]) }
        #expect(reorderSaves == 1)
        #expect(match.orderedParticipants.map(\.name) == ["Caro", "Ana", "Beto"])

        let undoSaves = try saveCount { try match.undo(Burako.self) }
        #expect(undoSaves == 1)
        #expect(match.orderedParticipants.map(\.name) == before)
    }
}
