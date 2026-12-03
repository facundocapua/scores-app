import CoreGraphics
import Foundation

/// A tile found in a frame, in pixels of the analyzed image.
struct TileRegion: Equatable, Sendable {
    var center: CGPoint
    /// Rotation of the tile's "up" from screen up, clockwise, in radians.
    var angle: Double
    /// Width and height of the tile as it stands (up is along the height).
    var size: CGSize
    /// Tiles that touch each other share a meld.
    var meld: Int
    /// How much it looks like a tile, 0...1.
    var score: Double
}

struct Segmentation: Sendable {
    var regions: [TileRegion]
    var imageSize: CGSize
    /// Mean brightness of the frame, 0...1, for the low-light hint.
    var meanLuma: Double
}

/// Finds ivory tiles with plain pixel work: the ivory color mask, connected blobs, the smallest
/// rotated rectangle around each and, for melds (tiles touching each other make one long
/// blob), a split by the tile proportions. No Vision here: it is cheap enough for the live
/// preview.
enum TileSegmenter {
    /// Width / height of a tile.
    static let tileAspect = 0.76
    /// A blob longer than this (long / short side) is a meld of several tiles.
    static let meldRatio = 1.40

    static func segment(_ image: CGImage, analysisSide: Int = 480) -> Segmentation {
        let scale = Double(analysisSide) / Double(max(image.width, image.height))
        let width = max(Int((Double(image.width) * min(scale, 1)).rounded()), 1)
        let height = max(Int((Double(image.height) * min(scale, 1)).rounded()), 1)
        let size = CGSize(width: image.width, height: image.height)
        guard let pixels = rgba(image, width: width, height: height) else {
            return Segmentation(regions: [], imageSize: size, meanLuma: 0)
        }

        // Brightness (max channel) and saturation per pixel.
        var value = [Float](repeating: 0, count: width * height)
        var saturation = [Float](repeating: 0, count: width * height)
        var sum: Double = 0
        for index in 0..<(width * height) {
            let red = Float(pixels[index * 4]) / 255
            let green = Float(pixels[index * 4 + 1]) / 255
            let blue = Float(pixels[index * 4 + 2]) / 255
            let high = max(red, green, blue)
            let low = min(red, green, blue)
            value[index] = high
            saturation[index] = high > 0 ? (high - low) / high : 0
            sum += Double(high)
        }
        let meanLuma = sum / Double(width * height)

        // Ivory is the brightest unsaturated thing in the frame, whatever the light.
        let sorted = value.sorted()
        let reference = sorted[min(Int(Double(sorted.count) * 0.97), sorted.count - 1)]
        let threshold = max(reference * 0.74, 0.35)
        var mask = [Bool](repeating: false, count: width * height)
        for index in 0..<(width * height) {
            mask[index] = value[index] >= threshold && saturation[index] <= 0.3
        }

        let blobs = components(mask, width: width, height: height)
        let minimum = Double(width * height) * 0.0004
        let maximum = Double(width * height) * 0.6
        var shapes = blobs.compactMap { blob -> Shape? in
            guard Double(blob.count) >= minimum, Double(blob.count) <= maximum else { return nil }
            return Shape(blob)
        }
        // The inside of an 8, a 6, a 9 or a 0 is ivory too: a blob inside another one's
        // rectangle is not a tile.
        shapes = shapes.filter { inner in
            !shapes.contains { $0.count > inner.count * 2 && $0.contains(inner.center) }
        }
        guard !shapes.isEmpty else { return Segmentation(regions: [], imageSize: size, meanLuma: meanLuma) }

        // The unit height of a tile in this frame: the median over the blobs.
        let heights = shapes.map(\.unitHeight).sorted()
        let median = heights[heights.count / 2]
        shapes.removeAll { $0.unitHeight < median * 0.5 }

        var regions: [TileRegion] = []
        for (meld, shape) in shapes.enumerated() {
            regions += shape.tiles(meld: meld, medianHeight: median, inverseScale: 1 / min(scale, 1))
        }
        return Segmentation(regions: regions, imageSize: size, meanLuma: meanLuma)
    }

    // MARK: - Pixels

    private static func rgba(_ image: CGImage, width: Int, height: Int) -> [UInt8]? {
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? data : nil
    }

    /// 4-connected blobs of the mask, as lists of pixel coordinates.
    private static func components(_ mask: [Bool], width: Int, height: Int) -> [[SIMD2<Float>]] {
        var seen = [Bool](repeating: false, count: mask.count)
        var blobs: [[SIMD2<Float>]] = []
        var stack: [Int] = []
        for start in 0..<mask.count where mask[start] && !seen[start] {
            var points: [SIMD2<Float>] = []
            stack.append(start)
            seen[start] = true
            while let index = stack.popLast() {
                let (x, y) = (index % width, index / width)
                points.append(SIMD2(Float(x), Float(y)))
                if x > 0, mask[index - 1], !seen[index - 1] { seen[index - 1] = true; stack.append(index - 1) }
                if x < width - 1, mask[index + 1], !seen[index + 1] { seen[index + 1] = true; stack.append(index + 1) }
                if y > 0, mask[index - width], !seen[index - width] { seen[index - width] = true; stack.append(index - width) }
                if y < height - 1, mask[index + width], !seen[index + width] { seen[index + width] = true; stack.append(index + width) }
            }
            blobs.append(points)
        }
        return blobs
    }

    // MARK: - Shapes

    /// A blob with its smallest rotated rectangle.
    private struct Shape {
        var count: Int
        var filledCount = 0
        var boxAngle = 0.0
        var bounds = (minU: Float(0), maxU: Float(0), minV: Float(0), maxV: Float(0))
        /// Direction of the long side, radians (image coordinates, y down).
        var longAxis: Double
        var long: Double
        var short: Double
        var center: CGPoint

        init(_ points: [SIMD2<Float>]) {
            count = points.count
            func extents(_ angle: Double) -> (area: Double, minU: Float, maxU: Float, minV: Float, maxV: Float) {
                let (c, s) = (Float(cos(angle)), Float(sin(angle)))
                var (minU, maxU, minV, maxV) = (Float.infinity, -Float.infinity, Float.infinity, -Float.infinity)
                for point in points {
                    let u = point.x * c + point.y * s
                    let v = -point.x * s + point.y * c
                    minU = min(minU, u); maxU = max(maxU, u)
                    minV = min(minV, v); maxV = max(maxV, v)
                }
                return (Double(maxU - minU + 1) * Double(maxV - minV + 1), minU, maxU, minV, maxV)
            }
            var best = (angle: 0.0, area: Double.infinity)
            for degrees in stride(from: 0.0, to: 90.0, by: 3.0) {
                let area = extents(degrees * .pi / 180).area
                if area < best.area { best = (degrees * .pi / 180, area) }
            }
            for delta in stride(from: -2.5, through: 2.5, by: 0.5) {
                let angle = best.angle + delta * .pi / 180
                let area = extents(angle).area
                if area < best.area { best = (angle, area) }
            }
            let box = extents(best.angle)
            boxAngle = best.angle
            bounds = (box.minU, box.maxU, box.minV, box.maxV)
            // The area with the printed numbers filled in: per row of the box, from the first
            // to the last pixel of the blob.
            do {
                let (c, s) = (Float(cos(best.angle)), Float(sin(best.angle)))
                let rows = Int(box.maxV - box.minV) + 2
                var low = [Float](repeating: .infinity, count: rows)
                var high = [Float](repeating: -.infinity, count: rows)
                for point in points {
                    let u = point.x * c + point.y * s
                    let row = Int(-point.x * s + point.y * c - box.minV)
                    low[row] = min(low[row], u)
                    high[row] = max(high[row], u)
                }
                var area = 0.0
                for row in 0..<rows where high[row] >= low[row] { area += Double(high[row] - low[row] + 1) }
                filledCount = Int(area)
            }
            let (eu, ev) = (Double(box.maxU - box.minU + 1), Double(box.maxV - box.minV + 1))
            let (c, s) = (cos(best.angle), sin(best.angle))
            let (mu, mv) = (Double(box.minU + box.maxU) / 2, Double(box.minV + box.maxV) / 2)
            center = CGPoint(x: mu * c - mv * s, y: mu * s + mv * c)
            if eu >= ev {
                (longAxis, long, short) = (best.angle, eu, ev)
            } else {
                (longAxis, long, short) = (best.angle + .pi / 2, ev, eu)
            }
        }

        /// Whether a point of the image lies inside this blob's rectangle.
        func contains(_ point: CGPoint) -> Bool {
            let (c, s) = (Float(cos(boxAngle)), Float(sin(boxAngle)))
            let (x, y) = (Float(point.x), Float(point.y))
            let u = x * c + y * s
            let v = -x * s + y * c
            return u >= bounds.minU && u <= bounds.maxU && v >= bounds.minV && v <= bounds.maxV
        }

        var isMeld: Bool { long / short > TileSegmenter.meldRatio }

        /// Height of one tile in this blob.
        var unitHeight: Double { isMeld ? short : long }

        /// How much of the box the blob fills (the printed numbers leave holes).
        var fill: Double { Double(filledCount) / (long * short) }

        func tiles(meld: Int, medianHeight: Double, inverseScale: Double) -> [TileRegion] {
            let n = isMeld ? max(Int((long / (TileSegmenter.tileAspect * short)).rounded()), 2) : 1
            // Up is across the row of a meld, along the long side of a lone tile.
            let rowAxis = isMeld ? longAxis : longAxis + .pi / 2
            var up = (x: cos(rowAxis + .pi / 2), y: sin(rowAxis + .pi / 2))
            if up.y > 0.0001 || (abs(up.y) <= 0.0001 && up.x < 0) { up = (-up.x, -up.y) }
            let angle = atan2(up.x, -up.y)
            let (tileWidth, tileHeight) = isMeld ? (long / Double(n), short) : (short, long)

            let fillScore = clamp((fill - 0.5) / 0.22, low: 0.3)
            let ratio = tileHeight / medianHeight
            let sizeScore = (0.55...1.8).contains(ratio) ? 1.0 : 0.4
            let aspect = tileWidth / tileHeight
            let shapeScore = (0.55...0.95).contains(aspect) ? 1.0 : 0.5
            let score = min(fillScore, sizeScore, shapeScore)

            let spacing = long / Double(n)
            return (0..<n).map { index in
                let offset = (Double(index) - Double(n - 1) / 2) * spacing
                let row = (x: cos(rowAxis), y: sin(rowAxis))
                let center = CGPoint(
                    x: (self.center.x + (isMeld ? row.x * offset : 0)) * inverseScale,
                    y: (self.center.y + (isMeld ? row.y * offset : 0)) * inverseScale
                )
                // For a meld, the row runs along the long axis; make the row axis the one
                // the offsets walk along.
                return TileRegion(
                    center: center,
                    angle: angle,
                    size: CGSize(width: tileWidth * inverseScale, height: tileHeight * inverseScale),
                    meld: meld,
                    score: score
                )
            }
        }

        private func clamp(_ value: Double, low: Double) -> Double { min(max(value, low), 1) }
    }
}
