import CoreGraphics
import Foundation
import UIKit
@testable import Porotos

/// Synthetic photographs of Burako tiles, to exercise the recognition without real tiles. They
/// are NOT real photos: flat ivory tiles with Alfa Slab One numbers over a plain table, plus
/// noise, blur and dimming. Accuracy measured on them says little about real tiles under real
/// light (see ADR 0003, the decision gate).
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct SyntheticTile {
    var value: TileValue
    /// Index into the four tile colors.
    var colorIndex: Int
    /// Print the underline of a 6 or a 9.
    var underlined: Bool
}

/// Tiles touching in a row, or one lone tile, with a rotation of the whole row.
struct SyntheticGroup {
    var tiles: [SyntheticTile]
    var center: CGPoint
    /// Radians, clockwise: 0 reads upright, pi is upside down.
    var rotation: Double
}

struct SyntheticScene {
    enum Table { case felt, wood, dark }

    var groups: [SyntheticGroup]
    var table: Table = .felt
    /// 1 = bright, lower is dimmer.
    var brightness = 1.0
    var blur = 0.0
    var tileHeight = 190.0
    var size = CGSize(width: 1200, height: 1600)

    var groundTruth: [(center: CGPoint, group: TileGroup, value: TileValue)] = []

    var tileWidth: Double { tileHeight * 0.76 }
}

enum SyntheticRenderer {
    static let colors: [UIColor] = [0xC62828, 0x1E5BB8, 0x1F1F1F, 0x946409].map {
        UIColor(red: CGFloat(($0 >> 16) & 0xFF) / 255, green: CGFloat(($0 >> 8) & 0xFF) / 255, blue: CGFloat($0 & 0xFF) / 255, alpha: 1)
    }

    static func render(_ scene: SyntheticScene, seed: UInt64 = 1) -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: scene.size, format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            drawTable(cg, scene)
            for group in scene.groups {
                cg.saveGState()
                cg.translateBy(x: group.center.x, y: group.center.y)
                cg.rotate(by: group.rotation)
                let count = Double(group.tiles.count)
                for (index, tile) in group.tiles.enumerated() {
                    let offset = (Double(index) - (count - 1) / 2) * scene.tileWidth
                    drawTile(cg, tile, in: CGRect(
                        x: offset - scene.tileWidth / 2, y: -scene.tileHeight / 2,
                        width: scene.tileWidth, height: scene.tileHeight
                    ))
                }
                cg.restoreGState()
            }
        }
        var result = image.cgImage!
        result = degrade(result, scene: scene, seed: seed)
        return result
    }

    private static func drawTable(_ cg: CGContext, _ scene: SyntheticScene) {
        let colors: [CGColor]
        switch scene.table {
        case .felt: colors = [UIColor(red: 0.07, green: 0.23, blue: 0.25, alpha: 1).cgColor, UIColor(red: 0.05, green: 0.17, blue: 0.19, alpha: 1).cgColor]
        case .wood: colors = [UIColor(red: 0.45, green: 0.28, blue: 0.14, alpha: 1).cgColor, UIColor(red: 0.36, green: 0.21, blue: 0.1, alpha: 1).cgColor]
        case .dark: colors = [UIColor(red: 0.12, green: 0.12, blue: 0.13, alpha: 1).cgColor, UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1).cgColor]
        }
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
        cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: scene.size.height), options: [])
    }

    private static func drawTile(_ cg: CGContext, _ tile: SyntheticTile, in rect: CGRect) {
        let radius = rect.height * 0.12
        // Soft shadow under the tile.
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: rect.height * 0.04), blur: rect.height * 0.05, color: UIColor.black.withAlphaComponent(0.4).cgColor)
        cg.setFillColor(UIColor(red: 0.969, green: 0.949, blue: 0.902, alpha: 1).cgColor)
        cg.addPath(CGPath(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.fillPath()
        cg.restoreGState()
        cg.setStrokeColor(UIColor(red: 0.851, green: 0.812, blue: 0.722, alpha: 1).cgColor)
        cg.setLineWidth(2)
        cg.addPath(CGPath(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.strokePath()

        let color = colors[tile.colorIndex % colors.count]
        switch tile.value {
        case .joker:
            // A smiley, the way printed jokers look: a face, no number.
            let face = CGRect(x: rect.midX - rect.width * 0.28, y: rect.midY - rect.width * 0.28, width: rect.width * 0.56, height: rect.width * 0.56)
            cg.setStrokeColor(color.cgColor)
            cg.setLineWidth(rect.height * 0.025)
            cg.strokeEllipse(in: face)
            cg.setFillColor(color.cgColor)
            let eye = rect.width * 0.06
            cg.fillEllipse(in: CGRect(x: face.midX - face.width * 0.2 - eye / 2, y: face.midY - face.height * 0.12, width: eye, height: eye))
            cg.fillEllipse(in: CGRect(x: face.midX + face.width * 0.2 - eye / 2, y: face.midY - face.height * 0.12, width: eye, height: eye))
            cg.addArc(center: CGPoint(x: face.midX, y: face.midY + face.height * 0.02), radius: face.width * 0.28, startAngle: 0.35, endAngle: .pi - 0.35, clockwise: false)
            cg.strokePath()
        case .number(let number):
            let font = UIFont(name: "AlfaSlabOne-Regular", size: rect.height * 0.62) ?? .boldSystemFont(ofSize: rect.height * 0.62)
            let text = NSAttributedString(string: String(number), attributes: [.font: font, .foregroundColor: color])
            let size = text.size()
            // Tiles with two digits get squeezed a bit so they fit, as the printed ones do.
            let scale = min(1, rect.width * 0.82 / size.width)
            cg.saveGState()
            cg.translateBy(x: rect.midX, y: rect.midY - rect.height * 0.04)
            cg.scaleBy(x: scale, y: 1)
            UIGraphicsPushContext(cg)
            text.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
            UIGraphicsPopContext()
            if tile.underlined, number == 6 || number == 9 {
                let ink = font.capHeight
                let bar = CGRect(x: -size.width * 0.4, y: ink / 2 + rect.height * 0.07, width: size.width * 0.8, height: rect.height * 0.035)
                cg.setFillColor(color.cgColor)
                cg.fill(bar)
            }
            cg.restoreGState()
        }
    }

    /// Dimming, blur and sensor noise.
    private static func degrade(_ image: CGImage, scene: SyntheticScene, seed: UInt64) -> CGImage {
        let (width, height) = (image.width, image.height)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            if scene.blur > 0 {
                let ci = CIImage(cgImage: image).clampedToExtent().applyingGaussianBlur(sigma: scene.blur).cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
                let output = CIContext().createCGImage(ci, from: ci.extent)!
                context.draw(output, in: CGRect(x: 0, y: 0, width: width, height: height))
            } else {
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
        }
        var rng = SplitMix64(state: seed)
        let noise = 6.0
        for index in 0..<(width * height) {
            for channel in 0..<3 {
                let jitter = (Double(rng.next() % 1000) / 500 - 1) * noise
                let value = Double(data[index * 4 + channel]) * scene.brightness + jitter
                data[index * 4 + channel] = UInt8(min(max(value, 0), 255))
            }
        }
        let provider = CGDataProvider(data: Data(data) as CFData)!
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )!
    }
}

/// Random but reproducible scenes.
enum SyntheticScenes {
    static func random(seed: UInt64, kind: Kind) -> SyntheticScene {
        var rng = SplitMix64(state: seed &* 7919 &+ 17)
        func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &rng) < p }

        var scene = SyntheticScene(groups: [])
        scene.table = [.felt, .felt, .wood, .dark].randomElement(using: &rng)!
        scene.tileHeight = Double.random(in: 150...210, using: &rng)
        if chance(0.35) { scene.brightness = Double.random(in: 0.5...0.75, using: &rng) }
        if chance(0.3) { scene.blur = Double.random(in: 0.8...1.8, using: &rng) }

        func randomTile() -> SyntheticTile {
            let value: TileValue = chance(0.07) ? .joker : .number(Int.random(in: 1...13, using: &rng))
            return SyntheticTile(
                value: value, colorIndex: Int.random(in: 0..<4, using: &rng),
                underlined: !chance(kind == .noUnderline ? 1.1 : 0.15)
            )
        }

        var placed: [(CGPoint, Double)] = []
        func place(radius: Double) -> CGPoint? {
            for _ in 0..<200 {
                let point = CGPoint(
                    x: Double.random(in: (radius + 20)...(scene.size.width - radius - 20), using: &rng),
                    y: Double.random(in: (radius + 20)...(scene.size.height - radius - 20), using: &rng)
                )
                if placed.allSatisfy({ hypot($0.0.x - point.x, $0.0.y - point.y) > $0.1 + radius + 20 }) {
                    placed.append((point, radius))
                    return point
                }
            }
            return nil
        }

        let (singles, melds): (Int, Int)
        switch kind {
        case .inHand: (singles, melds) = (Int.random(in: 5...12, using: &rng), 0)
        case .melds: (singles, melds) = (0, Int.random(in: 2...4, using: &rng))
        case .mixed, .noUnderline: (singles, melds) = (Int.random(in: 2...5, using: &rng), Int.random(in: 1...2, using: &rng))
        }
        let rotations: [Double] = [0, 0, .pi, .pi / 2, -.pi / 2]
        for _ in 0..<melds {
            let length = Int.random(in: 3...6, using: &rng)
            let tiles = (0..<length).map { _ in randomTile() }
            let radius = Double(length) * scene.tileWidth / 2 + scene.tileHeight * 0.2
            let rotation = rotations.randomElement(using: &rng)! + Double.random(in: -0.12...0.12, using: &rng)
            guard let center = place(radius: radius) else { continue }
            scene.groups.append(SyntheticGroup(tiles: tiles, center: center, rotation: rotation))
        }
        for _ in 0..<singles {
            guard let center = place(radius: scene.tileHeight * 0.62) else { continue }
            let rotation = Double.random(in: 0..<(2 * .pi), using: &rng)
            scene.groups.append(SyntheticGroup(tiles: [randomTile()], center: center, rotation: rotation))
        }

        for group in scene.groups {
            let count = Double(group.tiles.count)
            for (index, tile) in group.tiles.enumerated() {
                let offset = (Double(index) - (count - 1) / 2) * scene.tileWidth
                let center = CGPoint(
                    x: group.center.x + cos(group.rotation) * offset,
                    y: group.center.y + sin(group.rotation) * offset
                )
                scene.groundTruth.append((center, tile.value.group, tile.value))
            }
        }
        return scene
    }

    enum Kind { case inHand, melds, mixed, noUnderline }
}
