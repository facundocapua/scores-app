import CoreGraphics
import Foundation
import UIKit
import Vision

/// The full recognition of a frozen frame: segment the tiles, read the number on each one with
/// Apple Vision text recognition, look for the underline of 6s and 9s and hand the raw
/// measurements to `TileInterpreter`. On device, offline, memory only (ADR 0003).
enum TileRecognizer {
    struct Outcome: Sendable {
        var tiles: [DetectedTile]
        var raw: [RawTile]
        var meanLuma: Double
        var millis: Int
    }

    private static let cropSize = CGSize(width: 96, height: 126)

    /// What the live preview shows: the tiles found, without reading them.
    static func preview(_ image: CGImage) -> (frames: [TileFrame], meanLuma: Double) {
        let segmentation = TileSegmenter.segment(image, analysisSide: 360)
        return (segmentation.regions.map { frame($0, imageSize: segmentation.imageSize) }, segmentation.meanLuma)
    }

    static func recognize(_ image: CGImage) -> Outcome {
        let started = Date()
        let segmentation = TileSegmenter.segment(image, analysisSide: 640)
        let source = UIImage(cgImage: image)

        var raw: [RawTile] = []
        for (index, region) in segmentation.regions.enumerated() {
            let crop = straighten(source, region: region)
            var underline = Underline.none
            var upright = Read(), flipped = Read()
            if let cgCrop = crop.cgImage, let mask = inkMask(of: cgCrop) {
                // Read the number alone, black on white, with the underline taken off.
                let analysis = UnderlineDetector.analyze(mask)
                underline = analysis.underline
                if let picture = picture(of: analysis.glyph) {
                    upright = read(picture, orientation: .up)
                    flipped = read(picture, orientation: .down)
                }
                // Some numbers (a pair of ones) are only read on the tile as it looks.
                if upright.reading == nil, flipped.reading == nil {
                    upright = read(cgCrop, orientation: .up)
                    flipped = read(cgCrop, orientation: .down)
                }
            }
            let misread = [upright, flipped].contains { $0.invalid && ($0.reading?.confidence ?? 0) >= TileInterpreter.minimumConfidence }
            raw.append(RawTile(
                id: index,
                frame: frame(region, imageSize: segmentation.imageSize),
                meld: region.meld,
                tileScore: region.score,
                upright: upright.reading,
                flipped: flipped.reading,
                underline: underline,
                misread: misread && upright.usable == nil && flipped.usable == nil
            ))
        }
        let tiles = TileInterpreter.interpret(raw)
        let millis = Int(Date().timeIntervalSince(started) * 1000)
        return Outcome(tiles: tiles, raw: raw, meanLuma: segmentation.meanLuma, millis: millis)
    }

    // MARK: - Geometry

    private static func frame(_ region: TileRegion, imageSize: CGSize) -> TileFrame {
        TileFrame(
            center: CGPoint(x: region.center.x / imageSize.width, y: region.center.y / imageSize.height),
            size: CGSize(width: region.size.width / imageSize.height, height: region.size.height / imageSize.height),
            angle: region.angle
        )
    }

    /// The tile cut out of the frame and turned so its "up" is up.
    private static func straighten(_ image: UIImage, region: TileRegion) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: cropSize, format: format)
        return renderer.image { context in
            let cg = context.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(origin: .zero, size: cropSize))
            cg.translateBy(x: cropSize.width / 2, y: cropSize.height / 2)
            cg.rotate(by: -region.angle)
            cg.scaleBy(x: cropSize.width / region.size.width, y: cropSize.height / region.size.height)
            cg.translateBy(x: -region.center.x, y: -region.center.y)
            image.draw(at: .zero)
        }
    }

    // MARK: - Reading

    private struct Read {
        var reading: TileReading?
        /// There is text that looks like digits but is not a tile number.
        var invalid: Bool { reading.map { !$0.isValid } ?? false }
        var usable: TileReading? {
            guard let reading, reading.isValid, reading.confidence >= TileInterpreter.minimumConfidence else { return nil }
            return reading
        }
    }

    /// Vision reads single glyphs better at one level or the other, so both run and the most
    /// confident reading wins (a valid number beats an invalid one at the same confidence).
    private static func read(_ picture: CGImage, orientation: CGImagePropertyOrientation) -> Read {
        var best: TileReading?
        for level in [VNRequestTextRecognitionLevel.fast, .accurate] {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-US"]
            if level == .accurate { request.customWords = (1...13).map(String.init) }
            let handler = VNImageRequestHandler(cgImage: picture, orientation: orientation, options: [:])
            do { try handler.perform([request]) } catch { continue }
            for observation in request.results ?? [] {
                guard let candidate = observation.topCandidates(1).first, let number = digits(candidate.string) else { continue }
                let reading = TileReading(number: number, confidence: Double(candidate.confidence))
                if let current = best {
                    let better = reading.confidence > current.confidence
                        || (reading.confidence == current.confidence && reading.isValid && !current.isValid)
                    if better { best = reading }
                } else {
                    best = reading
                }
            }
        }
        return Read(reading: best)
    }

    /// The number in a recognized string, if the whole string is digits (letters that look
    /// like them are read as digits).
    static func digits(_ text: String) -> Int? {
        let map: [Character: Character] = ["I": "1", "l": "1", "|": "1", "O": "0", "o": "0"]
        let cleaned = text.filter { !$0.isWhitespace }.map { map[$0] ?? $0 }
        guard !cleaned.isEmpty, cleaned.count <= 4, cleaned.allSatisfy(\.isNumber) else { return nil }
        return Int(String(cleaned))
    }

    // MARK: - Ink

    /// The printed number of a straightened crop as a binary picture: whatever differs from
    /// the ivory, inside the tile's edge.
    static func inkMask(of crop: CGImage) -> InkMask? {
        let (width, height) = (crop.width, crop.height)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        let (x0, x1) = (Int(Double(width) * 0.14), Int(Double(width) * 0.86))
        let (y0, y1) = (Int(Double(height) * 0.12), Int(Double(height) * 0.88))
        func pixel(_ x: Int, _ y: Int) -> (Double, Double, Double) {
            let index = (y * width + x) * 4
            return (Double(data[index]), Double(data[index + 1]), Double(data[index + 2]))
        }
        // The ivory is the median color of the inside.
        var reds: [Double] = [], greens: [Double] = [], blues: [Double] = []
        for y in y0..<y1 { for x in x0..<x1 {
            let (r, g, b) = pixel(x, y)
            reds.append(r); greens.append(g); blues.append(b)
        } }
        func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }
        let (mr, mg, mb) = (median(reds), median(greens), median(blues))

        var ink: [Bool] = []
        for y in y0..<y1 { for x in x0..<x1 {
            let (r, g, b) = pixel(x, y)
            ink.append((abs(r - mr) + abs(g - mg) + abs(b - mb)) / 255 > 0.45)
        } }
        return InkMask(width: x1 - x0, height: y1 - y0, pixels: ink)
    }

    /// Black ink on white, larger and with a margin: the picture text recognition reads best,
    /// whatever the color of the number.
    static func picture(of mask: InkMask, scale: Int = 3, margin: Int = 40) -> CGImage? {
        let (width, height) = (mask.width * scale + margin * 2, mask.height * scale + margin * 2)
        var data = [UInt8](repeating: 255, count: width * height)
        for y in 0..<mask.height { for x in 0..<mask.width where mask[x, y] {
            for dy in 0..<scale { for dx in 0..<scale {
                data[(y * scale + dy + margin) * width + x * scale + dx + margin] = 0
            } }
        } }
        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}
