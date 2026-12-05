import Foundation
import Testing
@testable import Porotos

/// The JSON in `Fixtures/` is today's encoding of every Variant, Entry log and draft, as shipped
/// to TestFlight. If one of these tests fails, a Codable change would stop old Matches from
/// opening: make the change additive (see ADR 0004) instead of editing the fixture.
struct CodableGoldenTests {
    private final class Token {}

    private func fixture(_ name: String) throws -> Data {
        let bundle = Bundle(for: Token.self)
        let url = try #require(bundle.url(forResource: name, withExtension: "json"), "missing fixture \(name)")
        return try Data(contentsOf: url)
    }

    private func decode<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        try Coding.decode(type, from: fixture(name))
    }

    @Test func trucoVariant() throws {
        #expect(try decode(Truco.Variant.self, "truco-variant") == .to30)
    }

    @Test func trucoLog() throws {
        let log = try decode(EntryLog<Truco.Entry>.self, "truco-log")
        #expect(log.entries == [.init(team: 1, points: 1), .init(team: 0, points: 1), .init(team: 1, points: -1), .init(team: 0, points: 2)])
        #expect(log.anchor == TurnAnchor(entryCount: 3, participant: 0))
        #expect(log.canUndo)
        var undone = log
        undone.undo()
        #expect(undone.entries.count == 3)
        undone.undo()
        #expect(undone.entries == [.init(team: 0, points: 1), .init(team: 1, points: 1), .init(team: 0, points: -1)])
        #expect(undone.anchor == nil)
    }

    @Test func trucoLogReorderedTwice() throws {
        var log = try decode(EntryLog<Truco.Entry>.self, "truco-log-reordered-twice")
        #expect(log.lastReorder == [1, 0])
        log.undo()
        #expect(log.anchor == TurnAnchor(entryCount: 2, participant: 0))
        #expect(log.entries == [.init(team: 1, points: 1), .init(team: 0, points: 2)])
    }

    @Test func generalaVariant() throws {
        #expect(try decode(Generala.Variant.self, "generala-variant") == Generala.Variant(servedGeneralaWins: false))
    }

    @Test func generalaLog() throws {
        let log = try decode(EntryLog<Generala.Entry>.self, "generala-log")
        #expect(log.entries == [
            .init(participant: 0, category: .ones, mark: .points(4)),
            .init(participant: 1, category: .generala, mark: .points(50), served: true),
        ])
        var undone = log
        undone.undo()
        #expect(undone.entries.count == 3)
        #expect(undone.entries[2] == .init(participant: 0, category: .twos, mark: .scratched))
    }

    @Test func burakoVariant() throws {
        #expect(try decode(Burako.Variant.self, "burako-variant") == Burako.Variant(target: 2500, muerto: .subtractsOnly))
    }

    private var sampleHand: Burako.Hand {
        var hand = Burako.Hand(participantCount: 2)
        hand.lines[0] = Burako.Line(cleanCanastas: 1, dirtyCanastas: 2, tilesMelded: 120, tilesInHand: 15, wentOut: true, tookMuerto: true)
        hand.lines[1] = Burako.Line(cleanCanastas: 0, dirtyCanastas: 1, tilesMelded: 40, tilesInHand: 60, wentOut: false, tookMuerto: false)
        return hand
    }

    @Test func burakoLog() throws {
        let log = try decode(EntryLog<Burako.Hand>.self, "burako-log")
        #expect(log.entries == [sampleHand, sampleHand])
        var undone = log
        undone.undo()
        #expect(undone.entries[1] == Burako.Hand(participantCount: 2))
    }

    @Test func burakoDraft() throws {
        #expect(try decode(Burako.Draft.self, "burako-draft") == Burako.Draft(hand: sampleHand, participant: 1))
    }

    // MARK: - Tolerance

    @Test func aLogWithoutTheVersionMarkerReadsAsVersionOne() throws {
        let log = try decode(EntryLog<Truco.Entry>.self, "truco-log")
        let encoded = try Coding.encode(log)
        #expect(String(decoding: encoded, as: UTF8.self).contains("\"version\":1"))
        #expect(try Coding.decode(EntryLog<Truco.Entry>.self, from: encoded) == log)
    }

    @Test func aLogFromANewerVersionIsRefusedInsteadOfReadWrongly() {
        let json = Data(#"{"version":99,"entries":[],"changes":[]}"#.utf8)
        #expect(throws: DecodingError.self) { try Coding.decode(EntryLog<Truco.Entry>.self, from: json) }
    }

    @Test func fieldsAddedLaterReadWithDefaults() throws {
        let line = try Coding.decode(Burako.Line.self, from: Data(#"{"cleanCanastas":2}"#.utf8))
        #expect(line == Burako.Line(cleanCanastas: 2))
        let variant = try Coding.decode(Burako.Variant.self, from: Data(#"{"target":3000}"#.utf8))
        #expect(variant == Burako.standardVariant)
        let entry = try Coding.decode(
            Generala.Entry.self,
            from: Data(#"{"participant":0,"category":0,"mark":{"scratched":{}}}"#.utf8)
        )
        #expect(entry.served == false)
        let draft = try Coding.decode(Burako.Draft.self, from: Data(#"{"hand":{"lines":[]}}"#.utf8))
        #expect(draft.participant == 0)
    }

    @Test func unknownKeysAreIgnored() throws {
        let variant = try Coding.decode(Truco.Variant.self, from: Data(#"{"target":15,"somethingNew":true}"#.utf8))
        #expect(variant == .to15)
    }
}
