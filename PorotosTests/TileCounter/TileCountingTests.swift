import Testing
@testable import Porotos

struct TileGroupTests {
    @Test(arguments: [
        (1, 15), (2, 20), (3, 5), (4, 5), (5, 5), (6, 5), (7, 5),
        (8, 10), (9, 10), (10, 10), (11, 10), (12, 10), (13, 10),
    ])
    func pointsPerNumber(number: Int, points: Int) throws {
        let group = try #require(TileGroup(number: number))
        #expect(group.points == points)
    }

    @Test func jokerIsWorthFifty() {
        #expect(TileGroup.joker.points == 50)
        #expect(TileValue.joker.group == .joker)
    }

    @Test func numbersOutsideTheTilesHaveNoGroup() {
        #expect(TileGroup(number: 0) == nil)
        #expect(TileGroup(number: 14) == nil)
    }

    @Test func spokenRowReadsCountAndPoints() {
        #expect(TileGroup.eightToThirteen.spoken(count: 4) == "Del 8 al 13: 4 fichas, 40 puntos")
        #expect(TileGroup.joker.spoken(count: 1) == "Comodín: 1 ficha, 50 puntos")
    }

    @Test func countsAddUpPoints() {
        var counts = TileCounts()
        counts[.joker] = 1
        counts[.two] = 1
        counts[.one] = 2
        counts[.eightToThirteen] = 4
        counts[.threeToSeven] = 3
        #expect(counts.points == 50 + 20 + 30 + 40 + 15)
        #expect(counts.tiles == 11)
    }
}

struct TileTallyTests {
    private func tile(_ id: Int, _ state: DetectedTile.State) -> DetectedTile {
        DetectedTile(id: id, frame: .zero, state: state)
    }

    private func shot(_ id: Int, _ states: [DetectedTile.State]) -> TileShot {
        TileShot(id: id, tiles: states.enumerated().map { tile($0.offset, $0.element) })
    }

    @Test func totalsAcrossShots() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.joker), .value(.number(8)), .value(.number(8))]))
        tally.add(shot(1, [.value(.number(2)), .value(.number(5))]))
        #expect(tally.total == 50 + 10 + 10 + 20 + 5)
        #expect(tally.count(.eightToThirteen) == 2)
    }

    @Test func aDoubtBlocksTheTotalUntilResolved() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(3)), .doubt(.sixOrNine)]))
        #expect(tally.total == nil)
        #expect(tally.hasDoubts)
        tally.resolve(tile: 1, inShot: 0, as: .group(.eightToThirteen))
        #expect(tally.total == 5 + 10)
        #expect(!tally.hasDoubts)
    }

    @Test func aSixCountsFiveAndANineCountsTen() {
        var six = TileTally()
        six.add(shot(0, [.doubt(.sixOrNine)]))
        six.resolve(tile: 0, inShot: 0, as: .group(.threeToSeven))
        var nine = TileTally()
        nine.add(shot(0, [.doubt(.sixOrNine)]))
        nine.resolve(tile: 0, inShot: 0, as: .group(.eightToThirteen))
        #expect(six.total == 5)
        #expect(nine.total == 10)
    }

    @Test func notATileBlocksAndRemovingItLeavesNothing() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(10)), .doubt(.notATile)]))
        #expect(tally.total == nil)
        tally.resolve(tile: 1, inShot: 0, as: .remove)
        #expect(tally.total == 10)
        #expect(tally.counts.tiles == 1)
    }

    @Test func aDoubtInAnyShotBlocks() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(10))]))
        tally.add(shot(1, [.doubt(.notATile)]))
        #expect(tally.total == nil)
        #expect(tally.openDoubts.map(\.shot) == [1])
    }

    @Test func aDecisionOverridesWhatWasRead() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(8)), .value(.number(8))]))
        tally.resolve(tile: 0, inShot: 0, as: .group(.joker))
        tally.resolve(tile: 1, inShot: 0, as: .remove)
        #expect(tally.total == 50)
        #expect(!tally.hasDoubts)
    }

    @Test func aDecisionCanBeTakenBack() {
        var tally = TileTally()
        tally.add(shot(0, [.doubt(.sixOrNine)]))
        tally.resolve(tile: 0, inShot: 0, as: .group(.threeToSeven))
        tally.reopen(tile: 0, inShot: 0)
        #expect(tally.total == nil)
    }

    @Test func steppersAdjustTheCountAndStayAboveZero() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(2)), .value(.number(13))]))
        tally.step(.two, by: 1)
        tally.step(.joker, by: 1)
        tally.step(.eightToThirteen, by: -1)
        tally.step(.eightToThirteen, by: -1)
        #expect(tally.count(.two) == 2)
        #expect(tally.count(.joker) == 1)
        #expect(tally.count(.eightToThirteen) == 0)
        #expect(tally.total == 40 + 50)
    }

    @Test func adjustmentsSurviveANewShot() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(8))]))
        tally.step(.eightToThirteen, by: 1)
        tally.add(shot(1, [.value(.number(9))]))
        #expect(tally.count(.eightToThirteen) == 3)
    }

    @Test func settingACountSetsItExactly() {
        var tally = TileTally()
        tally.add(shot(0, [.value(.number(8))]))
        tally.setCount(5, for: .eightToThirteen)
        #expect(tally.count(.eightToThirteen) == 5)
        tally.setCount(0, for: .eightToThirteen)
        #expect(tally.total == 0)
    }

    @Test func emptyTallyTotalsZero() {
        #expect(TileTally().total == 0)
    }
}

struct UnderlineDetectorTests {
    /// A 12 x 20 mask with a "glyph" block and an optional bar.
    private func mask(glyph: ClosedRange<Int>, bar: ClosedRange<Int>?) -> InkMask {
        var pixels = [Bool](repeating: false, count: 12 * 20)
        for y in glyph { for x in 3...8 { pixels[y * 12 + x] = true } }
        if let bar { for y in bar { for x in 3...8 { pixels[y * 12 + x] = true } } }
        return InkMask(width: 12, height: 20, pixels: pixels)
    }

    @Test func barUnderTheGlyph() {
        #expect(UnderlineDetector.detect(mask(glyph: 2...13, bar: 16...17)) == .below)
    }

    @Test func barOverTheGlyph() {
        #expect(UnderlineDetector.detect(mask(glyph: 6...17, bar: 2...3)) == .above)
    }

    @Test func noBar() {
        #expect(UnderlineDetector.detect(mask(glyph: 4...15, bar: nil)) == .none)
    }

    @Test func aBarTouchingTheGlyphIsNotAnUnderline() {
        #expect(UnderlineDetector.detect(mask(glyph: 2...13, bar: 14...15)) == .none)
    }

    @Test func emptyMask() {
        #expect(UnderlineDetector.detect(InkMask(width: 4, height: 4, pixels: [Bool](repeating: false, count: 16))) == .none)
    }
}
