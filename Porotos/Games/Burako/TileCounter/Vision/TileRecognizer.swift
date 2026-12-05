import CoreGraphics
import Foundation

/// The full recognition of a frozen frame (ADR 0003): find the embossed circle on each tile,
/// let the circle give the tile's position, size and orientation, cut the number out upright,
/// read it with Apple Vision text recognition and hand the raw measurements to
/// `TileInterpreter`. On device, offline, memory only.
enum TileRecognizer {
    struct Outcome: Sendable {
        var tiles: [DetectedTile]
        var raw: [RawTile]
        var meanLuma: Double
        var millis: Int
    }

    /// Long side of the frame used to find the circles.
    private static let previewSide = 640
    private static let recognizeSide = 800

    /// What the live preview shows: the tiles found, without reading them.
    static func preview(_ image: CGImage) -> (frames: [TileFrame], meanLuma: Double) {
        guard let buffer = PixelBuffer(image, longSide: previewSide) else { return ([], 0) }
        let circles = CircleDetector.detect(buffer)
        return (TileAnalyzer.frames(buffer, circles: circles, image: image), buffer.meanLuma)
    }

    static func recognize(_ image: CGImage) -> Outcome {
        let started = Date()
        guard let buffer = PixelBuffer(image, longSide: recognizeSide) else {
            return Outcome(tiles: [], raw: [], meanLuma: 0, millis: 0)
        }
        let circles = CircleDetector.detect(buffer)
        let raw = TileAnalyzer.analyze(buffer, circles: circles, image: image)
        let tiles = TileInterpreter.interpret(raw)
        let millis = Int(Date().timeIntervalSince(started) * 1000)
        return Outcome(tiles: tiles, raw: raw, meanLuma: buffer.meanLuma, millis: millis)
    }

    /// The number in a recognized string, if the whole string is digits.
    static func digits(_ text: String) -> Int? { TileAnalyzer.digits(text) }
}
