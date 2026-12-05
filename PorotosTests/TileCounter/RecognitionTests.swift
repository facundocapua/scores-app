import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import Porotos

/// Runs the Vision pipeline on synthetic images. These are not photos of real tiles.
struct RecognitionTests {
    private func scene(_ tiles: [SyntheticTile], rotation: Double = 0) -> SyntheticScene {
        var scene = SyntheticScene(groups: [])
        scene.groups = [SyntheticGroup(tiles: tiles, center: CGPoint(x: 600, y: 800), rotation: rotation)]
        return scene
    }

    @Test func findsTheCircleOfASingleTile() throws {
        let image = SyntheticRenderer.render(scene([SyntheticTile(value: .number(8), colorIndex: 0)]))
        let buffer = try #require(PixelBuffer(image, longSide: 800))
        #expect(CircleDetector.detect(buffer).count == 1)
    }

    @Test func findsOneCirclePerTileOfAMeld() throws {
        let tiles = (3...7).map { SyntheticTile(value: .number($0), colorIndex: $0 % 4) }
        let image = SyntheticRenderer.render(scene(tiles))
        let buffer = try #require(PixelBuffer(image, longSide: 800))
        #expect(CircleDetector.detect(buffer).count == 5)
    }

    @Test func aDigitBowlIsNotACircle() throws {
        // Numbers with closed loops (6, 8, 9) must not look like the embossed ring.
        let tiles = [6, 8, 9].map { SyntheticTile(value: .number($0), colorIndex: 2) }
        let image = SyntheticRenderer.render(scene(tiles))
        let buffer = try #require(PixelBuffer(image, longSide: 800))
        #expect(CircleDetector.detect(buffer).count == 3)
    }

    @Test func readsANumber() {
        let image = SyntheticRenderer.render(scene([SyntheticTile(value: .number(12), colorIndex: 1)]))
        let outcome = TileRecognizer.recognize(image)
        #expect(outcome.tiles.first?.state == .value(.number(12)))
    }

    @Test func aTileWithAFaceAndNoNumberIsAJoker() {
        let image = SyntheticRenderer.render(scene([SyntheticTile(value: .joker, colorIndex: 0)]))
        let outcome = TileRecognizer.recognize(image)
        #expect(outcome.tiles.first?.state == .value(.joker), "\(outcome.raw)")
    }

    @Test func theCircleTellsASixFromANineInAnyRotation() {
        for rotation in [0.0, .pi / 2, .pi, -.pi / 2, 0.5, 2.6] {
            for number in [6, 9] {
                let image = SyntheticRenderer.render(scene([SyntheticTile(value: .number(number), colorIndex: 2)], rotation: rotation))
                let state = TileRecognizer.recognize(image).tiles.first?.state
                #expect(state == .value(.number(number)), "\(number) turned \(rotation)")
            }
        }
    }

    @Test func digitsParsing() {
        #expect(TileRecognizer.digits("13") == 13)
        #expect(TileRecognizer.digits(" 1 0 ") == 10)
        #expect(TileRecognizer.digits("IO") == 10)
        #expect(TileRecognizer.digits("Joker") == nil)
        #expect(TileRecognizer.digits("") == nil)
    }

    /// The honest number: on synthetic scenes only. Prints a report; the thresholds are loose
    /// guards against regressions, not a claim about real tiles.
    @Test func syntheticAccuracy() {
        var report = ""
        var overall = Score()
        for (kind, name) in [
            (SyntheticScenes.Kind.inHand, "tiles in hand"),
            (.melds, "melds"),
            (.mixed, "mixed"),
            (.sixNines, "6s and 9s, turned every way"),
        ] {
            var score = Score()
            for seed in 1...6 {
                let scene = SyntheticScenes.random(seed: UInt64(seed), kind: kind)
                let outcome = TileRecognizer.recognize(SyntheticRenderer.render(scene, seed: UInt64(seed)))
                score.add(scene: scene, outcome: outcome, size: scene.size)
            }
            report += "\(name): \(score.summary)\n"
            overall.merge(score)
        }
        report += "ALL: \(overall.summary)\n"
        print("SYNTHETIC ACCURACY (not real tiles)\n" + report)
        #expect(overall.recall >= 0.9)
        #expect(overall.wrongWithoutDoubt <= overall.matched / 10)
    }

    struct Score {
        var truth = 0
        var matched = 0
        var correct = 0
        var doubts = 0
        var wrongWithoutDoubt = 0
        var extra = 0
        var scenes = 0
        var sceneExact = 0
        var sceneExactAfterDoubts = 0

        var recall: Double { truth == 0 ? 1 : Double(matched) / Double(truth) }

        mutating func add(scene: SyntheticScene, outcome: TileRecognizer.Outcome, size: CGSize) {
            truth += scene.groundTruth.count
            scenes += 1
            var used = Set<Int>()
            var detectedCounts = TileCounts()
            var truthCounts = TileCounts()
            var resolvedCounts = TileCounts()
            for expected in scene.groundTruth {
                truthCounts[expected.group] += 1
                let candidates = outcome.tiles.filter { !used.contains($0.id) }.map { tile -> (DetectedTile, Double) in
                    let point = CGPoint(x: tile.frame.center.x * size.width, y: tile.frame.center.y * size.height)
                    return (tile, hypot(point.x - expected.center.x, point.y - expected.center.y))
                }
                guard let nearest = candidates.min(by: { $0.1 < $1.1 }), nearest.1 < scene.tileHeight * 0.45 else { continue }
                used.insert(nearest.0.id)
                matched += 1
                switch nearest.0.state {
                case .value(let value):
                    detectedCounts[value.group] += 1
                    resolvedCounts[value.group] += 1
                    if value.group == expected.group { correct += 1 } else {
                        wrongWithoutDoubt += 1
                    }
                case .doubt:
                    doubts += 1
                    // A user who answers the doubt correctly.
                    resolvedCounts[expected.group] += 1
                }
            }
            extra += outcome.tiles.count - used.count
            if detectedCounts == truthCounts { sceneExact += 1 }
            if resolvedCounts == truthCounts, outcome.tiles.count - used.count == 0 { sceneExactAfterDoubts += 1 }
        }

        mutating func merge(_ other: Score) {
            truth += other.truth; matched += other.matched; correct += other.correct
            doubts += other.doubts; wrongWithoutDoubt += other.wrongWithoutDoubt
            extra += other.extra; scenes += other.scenes
            sceneExact += other.sceneExact; sceneExactAfterDoubts += other.sceneExactAfterDoubts
        }

        var summary: String {
            func pct(_ part: Int, _ whole: Int) -> String {
                whole == 0 ? "n/a" : String(format: "%.1f%%", Double(part) / Double(whole) * 100)
            }
            return "tiles \(truth), found \(matched) (\(pct(matched, truth))), "
                + "right without asking \(correct) (\(pct(correct, truth))), asked \(doubts) (\(pct(doubts, truth))), "
                + "wrong without asking \(wrongWithoutDoubt) (\(pct(wrongWithoutDoubt, truth))), phantom tiles \(extra); "
                + "scenes exact before doubts \(sceneExact)/\(scenes), after answering doubts correctly \(sceneExactAfterDoubts)/\(scenes)"
        }
    }
}
