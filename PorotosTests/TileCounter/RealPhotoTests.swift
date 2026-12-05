import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Porotos

/// The honest measure: the recognizer on real photos of real tiles (ADR 0003). Three photos is a
/// tiny set, so these tests are a regression guard and a report, not proof of 95%: the owner's
/// shots from the test mode are the decision gate.
struct RealPhotoTests {
    private final class BundleToken {}

    struct GroundTruth: Decodable {
        struct Photo: Decodable {
            struct Tile: Decodable {
                var x: Double
                var y: Double
                var value: String?
            }
            var file: String
            var tiles: [Tile]
            var optional: [Tile]
        }
        var photos: [Photo]
    }

    /// What happened to one photo.
    struct Report {
        var file: String
        var expected = 0
        var found = 0
        var correct = 0
        var asked = 0
        var wrong = 0
        var missed = 0
        var phantoms = 0
        var millis = 0
        var details: [String] = []

        var summary: String {
            "\(file): expected \(expected), found \(found), correct \(correct), asked \(asked), wrong \(wrong), "
                + "missed \(missed), phantoms \(phantoms), \(millis) ms"
        }
    }

    private static func parse(_ text: String?) -> TileValue? {
        guard let text else { return nil }
        if text == "joker" { return .joker }
        return Int(text).map { .number($0) }
    }

    private static func load() throws -> (GroundTruth, Bundle) {
        let bundle = Bundle(for: BundleToken.self)
        let url = try #require(bundle.url(forResource: "ground-truth", withExtension: "json"))
        return (try JSONDecoder().decode(GroundTruth.self, from: Data(contentsOf: url)), bundle)
    }

    private static func image(_ file: String, in bundle: Bundle) throws -> CGImage {
        let url = try #require(bundle.url(forResource: file, withExtension: "jpg"))
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    /// Matches what was found against the ground truth by position.
    static func score(_ photo: GroundTruth.Photo, outcome: TileRecognizer.Outcome) -> Report {
        var report = Report(file: photo.file, expected: photo.tiles.count, millis: outcome.millis)
        var used = Set<Int>()
        func nearest(_ x: Double, _ y: Double, within limit: Double = 0.07) -> DetectedTile? {
            outcome.tiles
                .filter { !used.contains($0.id) }
                .map { ($0, hypot($0.frame.center.x - x, $0.frame.center.y - y)) }
                .filter { $0.1 < limit }
                .min { $0.1 < $1.1 }?.0
        }
        for expected in photo.tiles {
            guard let tile = nearest(expected.x, expected.y) else {
                report.missed += 1
                report.details.append("missed \(expected.value ?? "?") at (\(expected.x), \(expected.y))")
                continue
            }
            used.insert(tile.id)
            report.found += 1
            switch tile.state {
            case .value(let value):
                if value == Self.parse(expected.value) {
                    report.correct += 1
                } else {
                    report.wrong += 1
                    report.details.append("wrong: expected \(expected.value ?? "?"), read \(value) (\(tile.note))")
                }
            case .doubt(let doubt):
                report.asked += 1
                report.details.append("asked \(doubt.prompt) for \(expected.value ?? "?") (\(tile.note))")
            }
        }
        for tile in photo.optional {
            // Cut tiles are found with a less exact center.
            if let found = nearest(tile.x, tile.y, within: 0.12) { used.insert(found.id) }
        }
        let phantoms = outcome.tiles.filter { !used.contains($0.id) }
        report.phantoms = phantoms.count
        for tile in phantoms {
            report.details.append("phantom at (\(String(format: "%.2f", tile.frame.center.x)), \(String(format: "%.2f", tile.frame.center.y))): \(tile.state) (\(tile.note))")
        }
        return report
    }

    @Test func realPhotoAccuracy() throws {
        let (truth, bundle) = try Self.load()
        var reports: [Report] = []
        for photo in truth.photos {
            let image = try Self.image(photo.file, in: bundle)
            reports.append(Self.score(photo, outcome: TileRecognizer.recognize(image)))
        }
        var text = "REAL PHOTO ACCURACY (\(reports.count) photos: a tiny set)\n"
        for report in reports {
            text += "  " + report.summary + "\n"
            for detail in report.details { text += "    " + detail + "\n" }
        }
        let total = reports.reduce(0) { $0 + $1.expected }
        let correct = reports.reduce(0) { $0 + $1.correct }
        text += "  ALL: \(correct)/\(total) right without asking\n"
        print(text)

        for report in reports {
            #expect(report.wrong == 0, "\(report.file) reads a tile wrong without asking")
            #expect(report.missed == 0, "\(report.file) misses a tile")
            #expect(report.phantoms == 0, "\(report.file) invents a tile")
            #expect(report.asked == 0, "\(report.file) asks about a tile it should read")
            #expect(report.correct == report.expected, "\(report.file) is not fully correct")
        }
    }

    @Test func theLivePreviewFindsTheSameTiles() throws {
        let (truth, bundle) = try Self.load()
        for photo in truth.photos {
            let image = try Self.image(photo.file, in: bundle)
            let started = Date()
            let preview = TileRecognizer.preview(image)
            let millis = Int(Date().timeIntervalSince(started) * 1000)
            print("PREVIEW \(photo.file): \(preview.frames.count) tiles in \(millis) ms")
            // At least all the full tiles; the cut ones may or may not show.
            #expect(preview.frames.count >= photo.tiles.count, "\(photo.file) preview")
            #expect(preview.frames.count <= photo.tiles.count + photo.optional.count + 1, "\(photo.file) preview")
        }
    }

    @Test func recognitionAlsoWorksOnASmallerFrame() throws {
        // The live preview is a 720p frame; a recognition on one must still read.
        let (truth, bundle) = try Self.load()
        for photo in truth.photos {
            let full = try Self.image(photo.file, in: bundle)
            let factor = 1280.0 / Double(max(full.width, full.height))
            let width = Int(Double(full.width) * factor), height = Int(Double(full.height) * factor)
            let context = try #require(CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.interpolationQuality = .high
            context.draw(full, in: CGRect(x: 0, y: 0, width: width, height: height))
            let small = try #require(context.makeImage())
            let report = Self.score(photo, outcome: TileRecognizer.recognize(small))
            print("SMALL FRAME " + report.summary)
            #expect(report.wrong == 0 && report.missed == 0)
        }
    }
}
