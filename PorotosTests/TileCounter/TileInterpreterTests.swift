import Testing
@testable import Porotos

struct TileInterpreterTests {
    private func raw(
        _ id: Int,
        meld: Int = 0,
        score: Double = 0.9,
        up: (Int, Double)? = nil,
        flipped: (Int, Double)? = nil,
        underline: Underline = .none,
        misread: Bool = false
    ) -> RawTile {
        RawTile(
            id: id, frame: .zero, meld: meld, tileScore: score,
            upright: up.map { TileReading(number: $0.0, confidence: $0.1) },
            flipped: flipped.map { TileReading(number: $0.0, confidence: $0.1) },
            underline: underline, misread: misread
        )
    }

    private func state(_ tiles: [DetectedTile], _ id: Int) -> DetectedTile.State? {
        tiles.first { $0.id == id }?.state
    }

    @Test func aNumberIsReadAsItIs() {
        let tiles = TileInterpreter.interpret([raw(0, up: (8, 0.95))])
        #expect(state(tiles, 0) == .value(.number(8)))
    }

    @Test func aTurnedTileIsReadFromTheOtherOrientation() {
        let tiles = TileInterpreter.interpret([raw(0, up: (11, 0.2), flipped: (12, 0.95))])
        #expect(state(tiles, 0) == .value(.number(12)))
    }

    @Test func aTileShapedThingWithNoNumberIsAJoker() {
        let tiles = TileInterpreter.interpret([raw(0, score: 0.9)])
        #expect(state(tiles, 0) == .value(.joker))
    }

    @Test func aLowConfidenceReadingCountsAsNoNumber() {
        let tiles = TileInterpreter.interpret([raw(0, up: (5, 0.2))])
        #expect(state(tiles, 0) == .value(.joker))
    }

    @Test func aDoubtfulShapeWithNoNumberIsNotAJokerButADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, score: 0.5)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func digitsThatAreNotATileNumberAreADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, misread: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aNumberOutsideTheTilesIsIgnored() {
        let tiles = TileInterpreter.interpret([raw(0, up: (47, 0.99), misread: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    // MARK: - 6 and 9

    @Test func underlineBelowMeansUpright() {
        let six = TileInterpreter.interpret([raw(0, up: (6, 0.9), flipped: (9, 0.9), underline: .below)])
        let nine = TileInterpreter.interpret([raw(0, up: (9, 0.9), flipped: (6, 0.9), underline: .below)])
        #expect(state(six, 0) == .value(.number(6)))
        #expect(state(nine, 0) == .value(.number(9)))
    }

    @Test func underlineAboveMeansTheTileIsTurned() {
        // Read as a 6 on the crop, but upside down: it is a 9.
        let tiles = TileInterpreter.interpret([raw(0, up: (6, 0.9), flipped: (9, 0.9), underline: .above)])
        #expect(state(tiles, 0) == .value(.number(9)))
    }

    @Test func aSixNineWithNoUnderlineAndNoNeighborsIsADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, up: (6, 0.9))])
        #expect(state(tiles, 0) == .doubt(.sixOrNine))
    }

    @Test func neighborsOrientationResolvesASixNineWithNoUnderline() {
        let tiles = TileInterpreter.interpret([
            raw(0, up: (12, 0.95)),
            raw(1, up: (6, 0.9), flipped: (9, 0.9)),
            raw(2, up: (13, 0.95)),
        ])
        #expect(state(tiles, 1) == .value(.number(6)))
    }

    @Test func turnedNeighborsTurnTheSixNineToo() {
        let tiles = TileInterpreter.interpret([
            raw(0, up: (3, 0.1), flipped: (12, 0.95)),
            raw(1, up: (6, 0.9), flipped: (9, 0.9)),
            raw(2, up: (2, 0.1), flipped: (13, 0.95)),
        ])
        #expect(state(tiles, 1) == .value(.number(9)))
    }

    @Test func neighborsOnlyCountWithinTheirMeld() {
        let tiles = TileInterpreter.interpret([
            raw(0, meld: 0, up: (12, 0.95)),
            raw(1, meld: 1, up: (6, 0.9), flipped: (9, 0.9)),
        ])
        #expect(state(tiles, 1) == .doubt(.sixOrNine))
    }

    @Test func neighborsThatDisagreeLeaveTheDoubt() {
        let tiles = TileInterpreter.interpret([
            raw(0, up: (12, 0.95)),
            raw(1, up: (3, 0.1), flipped: (13, 0.95)),
            raw(2, up: (9, 0.9), flipped: (6, 0.9)),
        ])
        #expect(state(tiles, 2) == .doubt(.sixOrNine))
    }

    @Test func aTilesOwnUnderlineBeatsItsNeighbors() {
        let tiles = TileInterpreter.interpret([
            raw(0, up: (12, 0.95)),
            raw(1, up: (13, 0.95)),
            raw(2, up: (6, 0.9), flipped: (9, 0.9), underline: .above),
        ])
        #expect(state(tiles, 2) == .value(.number(9)))
    }

    @Test func aSymmetricNumberSaysNothingAboutOrientation() {
        let tiles = TileInterpreter.interpret([
            raw(0, up: (8, 0.9), flipped: (8, 0.88)),
            raw(1, up: (6, 0.9), flipped: (9, 0.9)),
        ])
        #expect(state(tiles, 0) == .value(.number(8)))
        #expect(state(tiles, 1) == .doubt(.sixOrNine))
    }

    @Test func aSixReadOnlyWhenTurnedStillNeedsItsOrientation() {
        // The crop shows a shape the recognizer only reads turned 180 degrees as a 9.
        let tiles = TileInterpreter.interpret([raw(0, flipped: (9, 0.9), underline: .below)])
        #expect(state(tiles, 0) == .value(.number(6)))
    }
}

struct CounterLogTests {
    private func counts(_ values: [TileGroup: Int]) -> TileCounts {
        var counts = TileCounts()
        for (group, value) in values { counts[group] = value }
        return counts
    }

    @Test func rendersDetectedAgainstCorrectedPerShot() {
        let entry = CounterLogEntry(
            field: "melded", shot: 1,
            detected: counts([.eightToThirteen: 3, .threeToSeven: 2]),
            doubts: 1,
            corrected: counts([.eightToThirteen: 4, .threeToSeven: 2]),
            millis: 840
        )
        let text = CounterLog.render([entry])
        #expect(text.contains("Shot 1 [melded] 840 ms, 1 doubt(s)"))
        #expect(text.contains("detected:  joker=0 2=0 1=0 8-13=3 3-7=2 | tiles=5 points=40"))
        #expect(text.contains("corrected: joker=0 2=0 1=0 8-13=4 3-7=2 | tiles=6 points=50"))
        #expect(text.contains("Tiles right without corrections: 5/6 (83%)"))
    }

    @Test func emptyLog() {
        #expect(CounterLog.render([]) == "No shots yet.")
    }
}
