import Foundation

/// A binary picture of the ink on a tile (true = a pixel of the printed number).
struct InkMask: Equatable, Sendable {
    var width: Int
    var height: Int
    var pixels: [Bool]

    init(width: Int, height: Int, pixels: [Bool]) {
        precondition(pixels.count == width * height)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    subscript(x: Int, y: Int) -> Bool { pixels[y * width + x] }

    /// Ink pixels in each row.
    var rowCounts: [Int] {
        (0..<height).map { y in (0..<width).reduce(0) { $0 + (self[$1, y] ? 1 : 0) } }
    }
}

/// Finds the bar printed under a 6 or a 9 (so they can be told apart when turned): a thin,
/// wide run of ink separated from the glyph by a gap.
enum UnderlineDetector {
    static func detect(_ mask: InkMask) -> Underline { analyze(mask).underline }

    /// The underline (if any) and the mask without it, so the number can be read on its own.
    static func analyze(_ mask: InkMask) -> (underline: Underline, glyph: InkMask) {
        let counts = mask.rowCounts
        // Runs of rows with ink, separated by blank rows.
        var runs: [(start: Int, end: Int)] = []
        var start: Int?
        for (y, count) in counts.enumerated() {
            if count > 0, start == nil { start = y }
            if count == 0, let begin = start {
                runs.append((begin, y - 1))
                start = nil
            }
        }
        if let begin = start { runs.append((begin, counts.count - 1)) }
        // Specks are not part of the glyph.
        runs = runs.filter { $0.end - $0.start + 1 >= 2 || (counts[$0.start...$0.end].max() ?? 0) >= 3 }
        guard runs.count >= 2, let first = runs.first, let last = runs.last else { return (.none, mask) }

        func extent(_ run: (start: Int, end: Int)) -> (min: Int, max: Int) {
            var (low, high) = (mask.width, -1)
            for y in run.start...run.end {
                for x in 0..<mask.width where mask[x, y] {
                    low = min(low, x)
                    high = max(high, x)
                }
            }
            return (low, high)
        }
        func isBar(_ bar: (start: Int, end: Int), over glyph: (start: Int, end: Int)) -> Bool {
            let barHeight = bar.end - bar.start + 1
            let glyphHeight = glyph.end - glyph.start + 1
            let (barWidth, glyphWidth) = (extent(bar), extent(glyph))
            let widthOfBar = barWidth.max - barWidth.min + 1
            let widthOfGlyph = glyphWidth.max - glyphWidth.min + 1
            return Double(barHeight) <= 0.3 * Double(glyphHeight)
                && Double(widthOfBar) >= 0.6 * Double(widthOfGlyph)
        }

        // The glyph is the tallest run; the bar is a thin one at an end.
        let glyph = runs.max { ($0.end - $0.start) < ($1.end - $1.start) }!
        func without(_ bar: (start: Int, end: Int)) -> InkMask {
            var pixels = mask.pixels
            for y in bar.start...bar.end { for x in 0..<mask.width { pixels[y * mask.width + x] = false } }
            return InkMask(width: mask.width, height: mask.height, pixels: pixels)
        }
        if last.start > glyph.end, isBar(last, over: glyph) { return (.below, without(last)) }
        if first.end < glyph.start, isBar(first, over: glyph) { return (.above, without(first)) }
        return (.none, mask)
    }
}
