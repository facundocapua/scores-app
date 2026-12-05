import CoreGraphics
import Foundation

/// A frame downscaled to an analysis size, as 8-bit RGBA, with the scale back to the original.
struct PixelBuffer: Sendable {
    var width: Int
    var height: Int
    var rgba: [UInt8]
    /// Original pixels per analysis pixel.
    var scale: Double
    /// Size of the original image.
    var originalSize: CGSize

    /// Draws `image` into a buffer whose long side is at most `longSide`.
    init?(_ image: CGImage, longSide: Int) {
        let factor = min(Double(longSide) / Double(max(image.width, image.height)), 1)
        let width = max(Int((Double(image.width) * factor).rounded()), 1)
        let height = max(Int((Double(image.height) * factor).rounded()), 1)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.width = width
        self.height = height
        self.rgba = data
        self.scale = 1 / factor
        self.originalSize = CGSize(width: image.width, height: image.height)
    }

    /// Luminance, 0...255.
    func luma() -> [Float] {
        var result = [Float](repeating: 0, count: width * height)
        for index in 0..<(width * height) {
            result[index] = 0.299 * Float(rgba[index * 4]) + 0.587 * Float(rgba[index * 4 + 1]) + 0.114 * Float(rgba[index * 4 + 2])
        }
        return result
    }

    /// Mean brightness, 0...1, for the low-light hint.
    var meanLuma: Double {
        var sum = 0.0
        var count = 0.0
        var index = 0
        // A sparse sample is enough.
        while index < width * height {
            sum += Double(max(rgba[index * 4], rgba[index * 4 + 1], rgba[index * 4 + 2]))
            count += 1
            index += 7
        }
        return sum / count / 255
    }

    func color(_ x: Int, _ y: Int) -> SIMD3<Float> {
        let index = (y * width + x) * 4
        return SIMD3(Float(rgba[index]), Float(rgba[index + 1]), Float(rgba[index + 2]))
    }
}
