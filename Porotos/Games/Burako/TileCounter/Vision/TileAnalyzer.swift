import CoreGraphics
import Foundation
import Vision

/// Turns a circle into a tile (ADR 0003). The circle sits on the tile's long axis, a fixed
/// distance from the end; the number is on the other side of it. The tile's axis comes from the
/// edges around the circle, and the side with the number from the printed ink, so the number is
/// cut out, turned upright and read. Because the circle fixes which way is up, a 6 is not a 9.
enum TileAnalyzer {
    /// Tile proportions in circle radii (measured on the owner's tiles).
    static let tileWidth = 4.8
    static let tileHeight = 6.8
    /// From the circle's center to the tile's center, toward the number.
    static let centerOffset = 1.7

    /// The crop that holds the number, in circle radii: across (centered) and along, from the
    /// circle outward.
    private static let cropAcross = 5.0
    private static let cropFrom = 1.15
    private static let cropTo = 5.6

    /// One way the tile may be pointing, with what the crop on that side shows.
    struct Side {
        var ivory: SIMD3<Float>
        var direction: SIMD2<Double>
        var crop: Crop
        var ink: InkStats
    }

    struct Crop {
        var width: Int
        var height: Int
        var rgba: [UInt8]
        var image: CGImage
        /// Pixels per circle radius.
        var pixelsPerRadius: Double
        /// The part of the crop that is the tile's face: columns, and rows from the top.
        var faceColumns: Range<Int>
        var faceTop: Int
    }

    struct InkStats {
        /// Share of the crop that is printed ink.
        var fraction: Double
        /// Ink bounding box in circle radii.
        var width: Double
        var height: Double
        /// Share of the face that is plain ivory: a crop that falls off the tile is table.
        var ivoryFraction: Double
        /// How far the ink's center is from the middle of the crop across the tile, 0 (in the
        /// middle) to 1 (at the edge). A digit sits in the middle; a neighbor's does not.
        var offCenter: Double

        var score: Double {
            fraction >= 0.015 && fraction <= 0.4 && ivoryFraction >= 0.45 ? fraction * max(0, 1 - offCenter) : 0
        }
        var jokerShaped: Bool {
            width >= 2.6 && height >= 2.6 && width / height >= 0.8 && width / height <= 1.25 && fraction <= 0.4
        }
    }

    // MARK: - Preview

    /// Where each tile is, without reading it: for the live preview.
    static func frames(_ buffer: PixelBuffer, circles: [TileCircle], image: CGImage) -> [TileFrame] {
        let gray = CircleDetector.blur(buffer.luma(), width: buffer.width, height: buffer.height)
        return circles.compactMap { circle in
            guard let sides = sides(of: circle, gray: gray, buffer: buffer, image: image) else { return nil }
            let best = sides.max { $0.ink.score < $1.ink.score } ?? sides[0]
            // A circle with nothing printed on any side is not a tile (a rounded corner, a mark).
            guard best.ink.score > 0 else { return nil }
            return frame(circle, direction: best.direction, buffer: buffer)
        }
    }

    // MARK: - Full analysis

    static func analyze(_ buffer: PixelBuffer, circles: [TileCircle], image: CGImage) -> [RawTile] {
        let gray = CircleDetector.blur(buffer.luma(), width: buffer.width, height: buffer.height)
        var tiles: [RawTile] = []
        for (index, circle) in circles.enumerated() {
            guard let sides = sides(of: circle, gray: gray, buffer: buffer, image: image) else { continue }
            // Most ink first: that is where the number is, unless a neighbor's digits are closer.
            let ranked = sides.sorted { $0.ink.score > $1.ink.score }
            let best = ranked[0]

            var reading: TileReading?
            var winner = best
            var misread = false
            var tried = 0
            for side in ranked where side.ink.score > 0 && tried < 3 {
                tried += 1
                let result = read(side)
                if let found = result.reading, found.isValid, found.confidence >= TileInterpreter.minimumConfidence {
                    reading = found
                    winner = side
                    break
                }
                if result.reading != nil, side.ink.score == best.ink.score { misread = true }
            }

            // The circle fixes which way is up, so a 6 and a 9 differ only by where the loop is:
            // that is measured on the ink, because text recognition mixes them up.
            var unsure = false
            if var found = reading, found.number == 6 || found.number == 9 {
                if let loop = loopPosition(winner.crop, ivory: winner.ivory), abs(loop - 0.5) > 0.08 {
                    found.number = loop < 0.5 ? 9 : 6
                    reading = found
                } else {
                    unsure = true
                }
            }

            tiles.append(RawTile(
                id: index,
                frame: frame(circle, direction: winner.direction, buffer: buffer),
                circleSupport: circle.support,
                reading: reading,
                misread: reading == nil && misread,
                orientationUnsure: unsure,
                jokerShapedInk: winner.ink.jokerShaped,
                hasInk: winner.ink.score > 0,
                cutByEdge: isCut(circle, direction: winner.direction, buffer: buffer),
                inkNote: String(format: "ink %.0f%% %.1fx%.1f", winner.ink.fraction * 100, winner.ink.width, winner.ink.height)
            ))
        }
        // A circle inside another tile's outline is a mark on that tile (the bowl of a digit,
        // say), not a tile: the firmer circle wins.
        // A faint circle with nothing readable on it is no tile either (a rounded corner).
        return tiles.filter { tile in
            let point = circles[tile.id].center
            if tile.circleSupport < TileInterpreter.trustedSupport, tile.reading == nil, !tile.jokerShapedInk { return false }
            return !tiles.contains { other in
                other.id != tile.id && other.circleSupport >= tile.circleSupport
                    && contains(other.frame, point: CGPoint(x: point.x * buffer.scale, y: point.y * buffer.scale), buffer: buffer)
            }
        }
    }

    /// Whether part of the tile is outside the frame: what is read on it cannot be trusted.
    private static func isCut(_ circle: TileCircle, direction: SIMD2<Double>, buffer: PixelBuffer) -> Bool {
        let radius = circle.radius * buffer.scale
        let center = SIMD2(circle.center.x * buffer.scale, circle.center.y * buffer.scale) + direction * centerOffset * radius
        let across = SIMD2(-direction.y, direction.x)
        let slack = radius * 0.3
        for (along, side) in [(1.0, 1.0), (1.0, -1.0), (-1.0, 1.0), (-1.0, -1.0)] {
            let corner = center + direction * along * tileHeight * radius / 2 + across * side * tileWidth * radius / 2
            if corner.x < -slack || corner.y < -slack
                || corner.x > buffer.originalSize.width + slack || corner.y > buffer.originalSize.height + slack { return true }
        }
        return false
    }

    /// Whether a point (original pixels) is well inside a tile's outline.
    private static func contains(_ frame: TileFrame, point: CGPoint, buffer: PixelBuffer) -> Bool {
        let height = buffer.originalSize.height
        let (dx, dy) = (point.x - frame.center.x * buffer.originalSize.width, point.y - frame.center.y * height)
        let (sine, cosine) = (sin(frame.angle), cos(frame.angle))
        // The tile's up on screen is (sin a, -cos a).
        let along = dx * sine - dy * cosine
        let across = dx * cosine + dy * sine
        return abs(along) < frame.size.height * height * 0.42 && abs(across) < frame.size.width * height * 0.42
    }

    // MARK: - Geometry

    static func frame(_ circle: TileCircle, direction: SIMD2<Double>, buffer: PixelBuffer) -> TileFrame {
        let radius = circle.radius * buffer.scale
        let center = CGPoint(
            x: (circle.center.x * buffer.scale + direction.x * centerOffset * radius) / buffer.originalSize.width,
            y: (circle.center.y * buffer.scale + direction.y * centerOffset * radius) / buffer.originalSize.height
        )
        return TileFrame(
            center: center,
            size: CGSize(width: tileWidth * radius / buffer.originalSize.height, height: tileHeight * radius / buffer.originalSize.height),
            angle: atan2(direction.x, -direction.y)
        )
    }

    /// The four ways a tile could point (up along the number), best guess for the axis first.
    private static func sides(of circle: TileCircle, gray: [Float], buffer: PixelBuffer, image: CGImage) -> [Side]? {
        let axis = axisAngle(around: circle, gray: gray, width: buffer.width, height: buffer.height)
        let ivory = CircleDetector.interiorColor(buffer, x: Int(circle.center.x), y: Int(circle.center.y), radius: circle.radius)
        let center = CGPoint(x: circle.center.x * buffer.scale, y: circle.center.y * buffer.scale)
        let radius = circle.radius * buffer.scale
        var result: [Side] = []
        for turn in 0..<4 {
            let angle = axis + Double(turn) * .pi / 2
            let direction = SIMD2(cos(angle), sin(angle))
            guard let crop = crop(image, center: center, radius: radius, direction: direction, ivory: ivory) else { continue }
            result.append(Side(ivory: ivory, direction: direction, crop: crop, ink: ink(in: crop, ivory: ivory)))
        }
        return result.isEmpty ? nil : result
    }

    /// The direction of the tile's sides near a circle, as an angle in (-45, 45] degrees (the
    /// sides come in perpendicular pairs): the printed numbers and the outline are aligned with
    /// them. Votes with the gradients around the circle.
    static func axisAngle(around circle: TileCircle, gray: [Float], width: Int, height: Int) -> Double {
        let reach = Int(circle.radius * 5.2)
        let (cx, cy) = (Int(circle.center.x), Int(circle.center.y))
        var (sumCos, sumSin) = (0.0, 0.0)
        for y in max(cy - reach, 2)..<min(cy + reach, height - 2) {
            for x in max(cx - reach, 2)..<min(cx + reach, width - 2) {
                let distance = hypot(Double(x - cx), Double(y - cy))
                guard distance > circle.radius * 1.6, distance < circle.radius * 5.2 else { continue }
                let index = y * width + x
                let gx = Double(gray[index + 1] - gray[index - 1])
                let gy = Double(gray[index + width] - gray[index - width])
                let magnitude = hypot(gx, gy)
                guard magnitude > 6 else { continue }
                let angle = atan2(gy, gx)
                let weight = min(magnitude, 60)
                sumCos += weight * cos(4 * angle)
                sumSin += weight * sin(4 * angle)
            }
        }
        return atan2(sumSin, sumCos) / 4
    }

    // MARK: - Crops

    /// The part of the tile that holds the number, cut out of the full-resolution image and
    /// turned so that `direction` (from the circle toward the number) is up.
    static func crop(_ image: CGImage, center: CGPoint, radius: Double, direction: SIMD2<Double>, ivory: SIMD3<Float>) -> Crop? {
        let half = radius * 6.5
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let region = CGRect(x: center.x - half, y: center.y - half, width: 2 * half, height: 2 * half).integral.intersection(bounds)
        guard !region.isEmpty, let sub = image.cropping(to: region) else { return nil }
        let origin = CGPoint(x: center.x - region.minX, y: center.y - region.minY)

        let perRadius = min(radius * 1.5, 34)
        let scale = perRadius / radius
        let width = Int((cropAcross * perRadius).rounded())
        let height = Int(((cropTo - cropFrom) * perRadius).rounded())
        var data = [UInt8](repeating: 255, count: width * height * 4)
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.setFillColor(CGColor(red: CGFloat(ivory.x / 255), green: CGFloat(ivory.y / 255), blue: CGFloat(ivory.z / 255), alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            // Work with y pointing down, like the image.
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            let (dx, dy) = (direction.x * scale, direction.y * scale)
            // out = A (p - origin) + (width / 2, height + from * perRadius)
            let (a, b, c, d) = (-dy, -dx, dx, -dy)
            let tx = Double(width) / 2 - (a * origin.x + c * origin.y)
            let ty = Double(height) + cropFrom * perRadius - (b * origin.x + d * origin.y)
            context.concatenate(CGAffineTransform(a: a, b: b, c: c, d: d, tx: tx, ty: ty))
            context.translateBy(x: 0, y: CGFloat(sub.height))
            context.scaleBy(x: 1, y: -1)
            context.draw(sub, in: CGRect(x: 0, y: 0, width: sub.width, height: sub.height))
            return true
        }
        guard drawn else { return nil }
        // Whatever lies outside the tile's face (its edge, the table, a neighbor) is blanked,
        // so it is neither read nor counted as ink: 2.05 radii either side of the axis and
        // up to 4.85 radii from the circle (the tile ends at about 5.1).
        let halfFace = Int((2.05 * perRadius).rounded())
        let topRows = Int(((cropTo - 4.85) * perRadius).rounded())
        for y in 0..<height {
            for x in 0..<width where y < topRows || abs(x - width / 2) > halfFace {
                let index = (y * width + x) * 4
                data[index] = UInt8(ivory.x); data[index + 1] = UInt8(ivory.y); data[index + 2] = UInt8(ivory.z)
            }
        }
        let image = data.withUnsafeMutableBytes { buffer -> CGImage? in
            CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.makeImage()
        }
        guard let image else { return nil }
        return Crop(
            width: width, height: height, rgba: data, image: image, pixelsPerRadius: perRadius,
            faceColumns: max(width / 2 - halfFace, 0)..<min(width / 2 + halfFace + 1, width), faceTop: topRows
        )
    }

    /// How much of a crop is printed ink: whatever differs a lot from the ivory of the tile.
    static func ink(in crop: Crop, ivory: SIMD3<Float>) -> InkStats {
        let limit = max(ivory.x, ivory.y, ivory.z) * 1.2
        var count = 0, plain = 0
        var sumX = 0.0
        var (minX, maxX, minY, maxY) = (crop.width, -1, crop.height, -1)
        var columns = [Int](repeating: 0, count: crop.width)
        var rows = [Int](repeating: 0, count: crop.height)
        for y in crop.faceTop..<crop.height {
            for x in crop.faceColumns {
                let index = (y * crop.width + x) * 4
                let difference = abs(Float(crop.rgba[index]) - ivory.x) + abs(Float(crop.rgba[index + 1]) - ivory.y) + abs(Float(crop.rgba[index + 2]) - ivory.z)
                if difference > limit {
                    count += 1
                    sumX += Double(x)
                    columns[x] += 1
                    rows[y] += 1
                } else if difference < limit * 0.35 {
                    plain += 1
                }
            }
        }
        // Specks and thin outlines do not count for the extent.
        for x in 0..<crop.width where columns[x] >= 3 { minX = min(minX, x); maxX = max(maxX, x) }
        for y in 0..<crop.height where rows[y] >= 3 { minY = min(minY, y); maxY = max(maxY, y) }
        let width = maxX >= minX ? Double(maxX - minX + 1) / crop.pixelsPerRadius : 0
        let height = maxY >= minY ? Double(maxY - minY + 1) / crop.pixelsPerRadius : 0
        let middle = Double(crop.width) / 2
        let offCenter = count > 0 ? abs(sumX / Double(count) - middle) / middle : 1
        let area = Double(crop.faceColumns.count * (crop.height - crop.faceTop))
        return InkStats(
            fraction: Double(count) / area, width: width, height: height,
            ivoryFraction: Double(plain) / area, offCenter: offCenter
        )
    }

    /// The crop as black ink on white, bigger and with a margin: text recognition reads that
    /// best whatever the color of the number, and when the photo is dim or the ivory is tinted.
    static func inkPicture(_ crop: Crop, ivory: SIMD3<Float>, scale: Int = 2, margin: Int = 24) -> CGImage? {
        let limit = max(ivory.x, ivory.y, ivory.z) * 1.0
        let (width, height) = (crop.width * scale + margin * 2, crop.height * scale + margin * 2)
        var data = [UInt8](repeating: 255, count: width * height)
        for y in 0..<crop.height {
            for x in 0..<crop.width {
                let index = (y * crop.width + x) * 4
                let difference = abs(Float(crop.rgba[index]) - ivory.x) + abs(Float(crop.rgba[index + 1]) - ivory.y) + abs(Float(crop.rgba[index + 2]) - ivory.z)
                guard difference > limit else { continue }
                for dy in 0..<scale {
                    for dx in 0..<scale { data[(y * scale + dy + margin) * width + x * scale + dx + margin] = 0 }
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }

    /// Where the closed loop of a 6 or a 9 sits in the glyph, from 0 (top) to 1 (bottom): the
    /// hole of the largest piece of ink. Nil when there is no loop (a blurry shot).
    static func loopPosition(_ crop: Crop, ivory: SIMD3<Float>) -> Double? {
        let (width, height) = (crop.width, crop.height)
        let limit = max(ivory.x, ivory.y, ivory.z)
        var ink = [Bool](repeating: false, count: width * height)
        for index in 0..<(width * height) {
            let difference = abs(Float(crop.rgba[index * 4]) - ivory.x) + abs(Float(crop.rgba[index * 4 + 1]) - ivory.y) + abs(Float(crop.rgba[index * 4 + 2]) - ivory.z)
            ink[index] = difference > limit
        }
        // The largest piece of ink is the digit.
        var label = [Int](repeating: -1, count: width * height)
        var best: (label: Int, size: Int)?
        var next = 0
        var stack: [Int] = []
        for start in 0..<(width * height) where ink[start] && label[start] < 0 {
            var size = 0
            label[start] = next
            stack.append(start)
            while let index = stack.popLast() {
                size += 1
                let (x, y) = (index % width, index / width)
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && nx < width && ny >= 0 && ny < height {
                    let neighbor = ny * width + nx
                    if ink[neighbor], label[neighbor] < 0 { label[neighbor] = next; stack.append(neighbor) }
                }
            }
            if size > (best?.size ?? 0) { best = (next, size) }
            next += 1
        }
        guard let glyph = best, glyph.size >= 30 else { return nil }
        var (minX, maxX, minY, maxY) = (width, -1, height, -1)
        for index in 0..<(width * height) where label[index] == glyph.label {
            let (x, y) = (index % width, index / width)
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
        guard maxY - minY >= 8, maxX - minX >= 4 else { return nil }
        // Whatever is not the glyph and cannot be reached from the outside of its box is a hole.
        let isGlyph: (Int) -> Bool = { label[$0] == glyph.label }
        var outside = [Bool](repeating: false, count: width * height)
        for y in minY...maxY {
            for x in minX...maxX where (x == minX || x == maxX || y == minY || y == maxY) {
                let index = y * width + x
                if !isGlyph(index), !outside[index] {
                    outside[index] = true
                    stack.append(index)
                }
            }
        }
        while let index = stack.popLast() {
            let (x, y) = (index % width, index / width)
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= minX && nx <= maxX && ny >= minY && ny <= maxY {
                let neighbor = ny * width + nx
                if !isGlyph(neighbor), !outside[neighbor] { outside[neighbor] = true; stack.append(neighbor) }
            }
        }
        var holeSum = 0.0, holeCount = 0.0
        for y in minY...maxY {
            for x in minX...maxX {
                let index = y * width + x
                if !isGlyph(index), !outside[index], !ink[index] { holeSum += Double(y); holeCount += 1 }
            }
        }
        guard holeCount >= 6 else { return nil }
        return (holeSum / holeCount - Double(minY)) / Double(maxY - minY)
    }

    // MARK: - Reading

    struct Read {
        var reading: TileReading?
    }

    /// Reads the number on an upright crop. Single glyphs are read unevenly at either level
    /// alone, so the accurate level goes first and the fast one is the fallback.
    static func read(_ side: Side) -> Read {
        let ivory = side.ivory
        let first = read(side.crop.image)
        if let reading = first.reading, reading.isValid, reading.confidence >= TileInterpreter.minimumConfidence { return first }
        // Second try: the number as black ink on white.
        guard let picture = inkPicture(side.crop, ivory: ivory) else { return first }
        let second = read(picture)
        if let reading = second.reading, reading.isValid { return second }
        return first.reading != nil ? first : second
    }

    private static func read(_ picture: CGImage) -> Read {
        var best: TileReading?
        for level in [VNRequestTextRecognitionLevel.accurate, .fast] {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-US"]
            request.minimumTextHeight = 0.05
            if level == .accurate { request.customWords = (1...13).map(String.init) }
            let handler = VNImageRequestHandler(cgImage: picture, orientation: .up, options: [:])
            do { try handler.perform([request]) } catch { continue }
            for observation in request.results ?? [] {
                guard let candidate = observation.topCandidates(1).first, let number = digits(candidate.string) else { continue }
                let reading = TileReading(number: number, confidence: Double(candidate.confidence))
                if let current = best {
                    let better = (reading.isValid && !current.isValid)
                        || (reading.isValid == current.isValid && reading.confidence > current.confidence)
                    if better { best = reading }
                } else {
                    best = reading
                }
            }
            if let best, best.isValid, best.confidence >= TileInterpreter.minimumConfidence { break }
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
}
