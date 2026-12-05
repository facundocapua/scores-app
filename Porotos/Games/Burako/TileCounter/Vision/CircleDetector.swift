import CoreGraphics
import Foundation

/// An embossed circle found in a frame, in analysis pixels.
struct TileCircle: Equatable, Sendable {
    var center: CGPoint
    var radius: Double
    /// Share of the circumference that voted for it, 0...1 (roughly).
    var support: Double
}

/// Finds the shallow ring embossed on every tile (ADR 0003). The ring is a faint shade, so this
/// is a circular Hough transform over weak edges only: strong edges are the printed numbers,
/// the tile outlines and the table, and are left out. Plain pixel work, cheap enough for the
/// live preview.
enum CircleDetector {
    /// Radius range as a fraction of the long side of the frame.
    static let radiusRange = 0.016...0.045

    static func detect(_ buffer: PixelBuffer) -> [TileCircle] {
        let (width, height) = (buffer.width, buffer.height)
        let long = Double(max(width, height))
        let minRadius = max(long * radiusRange.lowerBound, 5)
        let maxRadius = long * radiusRange.upperBound
        guard maxRadius > minRadius, width > 8, height > 8 else { return [] }

        let gray = blur(buffer.luma(), width: width, height: height)

        // Weak edges only: the ring is a few gray levels deep, the ink and the outlines are not.
        let (low, high): (Float, Float) = (1.5, 14)
        var edges: [(x: Float, y: Float, dx: Float, dy: Float)] = []
        for y in 2..<(height - 2) {
            for x in 2..<(width - 2) {
                let index = y * width + x
                let gx = (gray[index + 1] - gray[index - 1]) * 0.5
                let gy = (gray[index + width] - gray[index - width]) * 0.5
                let magnitude = (gx * gx + gy * gy).squareRoot()
                guard magnitude >= low, magnitude <= high else { continue }
                edges.append((Float(x), Float(y), gx / magnitude, gy / magnitude))
            }
        }

        // One radius at a time: every edge votes for the two centers it could belong to (the
        // shade is on either side of the ring), and the 3x3 sum of votes is compared with the
        // circumference.
        struct Peak { var x: Int; var y: Int; var radius: Double; var support: Double }
        var peaks: [Peak] = []
        var votes = [Float](repeating: 0, count: width * height)
        var touched: [Int] = []
        let radii = stride(from: minRadius, through: maxRadius, by: max(1, (maxRadius - minRadius) / 24)).map { $0 }
        for radius in radii {
            let r = Float(radius)
            for edge in edges {
                for sign: Float in [-1, 1] {
                    let cx = Int((edge.x + sign * edge.dx * r).rounded())
                    let cy = Int((edge.y + sign * edge.dy * r).rounded())
                    guard cx >= 1, cx < width - 1, cy >= 1, cy < height - 1 else { continue }
                    let index = cy * width + cx
                    if votes[index] == 0 { touched.append(index) }
                    votes[index] += 1
                }
            }
            let circumference = Float(2 * Double.pi * radius)
            let needed = circumference * 0.75
            for index in touched where votes[index] > 2 {
                var sum: Float = 0
                for dy in -1...1 { for dx in -1...1 { sum += votes[index + dy * width + dx] } }
                if sum >= needed {
                    peaks.append(Peak(x: index % width, y: index / width, radius: radius, support: Double(sum / circumference)))
                }
            }
            for index in touched { votes[index] = 0 }
            touched.removeAll(keepingCapacity: true)
        }
        peaks.sort { $0.support > $1.support }

        var circles: [TileCircle] = []
        for peak in peaks {
            let clash = circles.contains {
                hypot($0.center.x - Double(peak.x), $0.center.y - Double(peak.y)) < max($0.radius, peak.radius) * 3.0
            }
            if !clash, looksLikeARing(buffer, x: peak.x, y: peak.y, radius: peak.radius) {
                circles.append(TileCircle(center: CGPoint(x: Double(peak.x), y: Double(peak.y)), radius: peak.radius, support: peak.support))
            }
        }
        return withConsistentRadius(circles)
    }

    /// The circles of one photo are about the same size (the tiles are, and the phone is at one
    /// distance): what is much smaller or larger than the typical circle, weighted by how firm
    /// each one is, is a bowl of a digit or noise.
    static func withConsistentRadius(_ circles: [TileCircle]) -> [TileCircle] {
        guard circles.count > 1 else { return circles }
        let sorted = circles.sorted { $0.radius < $1.radius }
        let weights = sorted.map { pow($0.support, 4) }
        var running = 0.0
        var typical = sorted[0].radius
        for (circle, weight) in zip(sorted, weights) {
            running += weight
            typical = circle.radius
            if running >= weights.reduce(0, +) / 2 { break }
        }
        return circles.filter { $0.radius >= typical * 0.75 && $0.radius <= typical * 1.45 }
    }

    /// The median color inside a circle: the ivory of the tile.
    static func interiorColor(_ buffer: PixelBuffer, x: Int, y: Int, radius: Double) -> SIMD3<Float> {
        var inside: [SIMD3<Float>] = []
        let reach = Int(radius * 0.55) + 1
        for dy in -reach...reach {
            for dx in -reach...reach where Double(dx * dx + dy * dy).squareRoot() <= radius * 0.55 {
                let (px, py) = (x + dx, y + dy)
                if px >= 0, px < buffer.width, py >= 0, py < buffer.height { inside.append(buffer.color(px, py)) }
            }
        }
        guard !inside.isEmpty else { return .zero }
        func median(_ channel: KeyPath<SIMD3<Float>, Float>) -> Float {
            inside.map { $0[keyPath: channel] }.sorted()[inside.count / 2]
        }
        return SIMD3(median(\.x), median(\.y), median(\.z))
    }

    /// The inside and the rim of a real ring are plain ivory: no ink on them. A bowl of an 8 or
    /// a 9 has ink on its rim, the face of a joker has ink inside.
    static func looksLikeARing(_ buffer: PixelBuffer, x: Int, y: Int, radius: Double) -> Bool {
        let reach = Int(radius * 1.3) + 2
        guard x - reach >= 0, y - reach >= 0, x + reach < buffer.width, y + reach < buffer.height else { return false }
        let ivory = interiorColor(buffer, x: x, y: y, radius: radius)
        let high = max(ivory.x, ivory.y, ivory.z), low = min(ivory.x, ivory.y, ivory.z)
        guard high >= 90, high > 0, (high - low) / high < 0.4 else { return false }
        var ink = 0, total = 0
        for dy in -reach...reach {
            for dx in -reach...reach {
                let distance = Double(dx * dx + dy * dy).squareRoot()
                guard distance <= radius * 1.25, distance >= radius * 0.75 else { continue }
                total += 1
                let pixel = buffer.color(x + dx, y + dy)
                let difference = abs(pixel.x - ivory.x) + abs(pixel.y - ivory.y) + abs(pixel.z - ivory.z)
                if difference > high * 1.2 { ink += 1 }
            }
        }
        return Double(ink) / Double(total) < 0.04
    }

    static func blur(_ image: [Float], width: Int, height: Int) -> [Float] {
        var horizontal = image
        for y in 0..<height {
            for x in 1..<(width - 1) {
                let i = y * width + x
                horizontal[i] = (image[i - 1] + 2 * image[i] + image[i + 1]) * 0.25
            }
        }
        var result = horizontal
        for y in 1..<(height - 1) {
            for x in 0..<width {
                let i = y * width + x
                result[i] = (horizontal[i - width] + 2 * horizontal[i] + horizontal[i + width]) * 0.25
            }
        }
        return result
    }
}
