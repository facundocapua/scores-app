import Testing
@testable import Porotos

struct TileInterpreterTests {
    private func raw(
        _ id: Int,
        support: Double = 1.2,
        number: (Int, Double)? = nil,
        misread: Bool = false,
        unsure: Bool = false,
        face: Bool = false,
        ink: Bool = false,
        cut: Bool = false
    ) -> RawTile {
        RawTile(
            id: id, frame: .zero, circleSupport: support,
            reading: number.map { TileReading(number: $0.0, confidence: $0.1) },
            misread: misread, orientationUnsure: unsure, jokerShapedInk: face, hasInk: ink || number != nil || face, cutByEdge: cut
        )
    }

    private func state(_ tiles: [DetectedTile], _ id: Int) -> DetectedTile.State? {
        tiles.first { $0.id == id }?.state
    }

    @Test func aNumberIsReadAsItIs() {
        let tiles = TileInterpreter.interpret([raw(0, number: (8, 0.95))])
        #expect(state(tiles, 0) == .value(.number(8)))
    }

    @Test func aCircleWithAFaceAndNoNumberIsAJoker() {
        let tiles = TileInterpreter.interpret([raw(0, face: true)])
        #expect(state(tiles, 0) == .value(.joker))
    }

    @Test func aJokersFaceIsNotMistakenForDigits() {
        // The face makes text recognition see odd digits: still a joker.
        let tiles = TileInterpreter.interpret([raw(0, misread: true, face: true)])
        #expect(state(tiles, 0) == .value(.joker))
    }

    @Test func aLowConfidenceReadingCountsAsNoNumber() {
        let tiles = TileInterpreter.interpret([raw(0, number: (5, 0.2), ink: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aNumberOutsideTheTilesIsADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, number: (47, 0.99), misread: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aCircleWithNothingPrintedIsADoubtNotAJoker() {
        let tiles = TileInterpreter.interpret([raw(0)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func inkThatIsNotAFaceNorANumberIsADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, ink: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aFaintCircleIsNotTrustedEvenWithANumber() {
        let tiles = TileInterpreter.interpret([raw(0, support: 0.7, number: (8, 0.95))])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aFaintCircleWithAFaceIsNotAJokerYet() {
        let tiles = TileInterpreter.interpret([raw(0, support: 0.7, face: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    @Test func aTileCutByTheEdgeIsADoubtEvenIfItReadsAsANumber() {
        let tiles = TileInterpreter.interpret([raw(0, number: (1, 0.9), cut: true)])
        #expect(state(tiles, 0) == .doubt(.notATile))
    }

    // MARK: - 6 and 9

    @Test func theCircleSettlesSixAndNine() {
        // The orientation is known from the circle: no doubt for a 6 or a 9.
        let tiles = TileInterpreter.interpret([raw(0, number: (6, 0.9)), raw(1, number: (9, 0.9))])
        #expect(state(tiles, 0) == .value(.number(6)))
        #expect(state(tiles, 1) == .value(.number(9)))
    }

    @Test func aSixNineWithUnsureOrientationIsADoubt() {
        let tiles = TileInterpreter.interpret([raw(0, number: (6, 0.9), unsure: true)])
        #expect(state(tiles, 0) == .doubt(.sixOrNine))
    }

    @Test func unsureOrientationDoesNotMatterForOtherNumbers() {
        let tiles = TileInterpreter.interpret([raw(0, number: (8, 0.9), unsure: true)])
        #expect(state(tiles, 0) == .value(.number(8)))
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
