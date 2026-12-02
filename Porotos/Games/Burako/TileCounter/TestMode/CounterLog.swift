import Foundation

/// One shot in the test-mode log: what the recognizer found against what the user ended with.
struct CounterLogEntry: Equatable, Codable, Sendable {
    var field: String
    var shot: Int
    var detected: TileCounts
    /// Doubts the recognizer raised in this shot.
    var doubts: Int
    var corrected: TileCounts
    var millis: Int
}

/// The text of "Copiar resultados" (test mode). Plain, English, one line per shot, so it can be
/// pasted into a message and compared by hand against the real tiles.
enum CounterLog {
    static func render(_ entries: [CounterLogEntry]) -> String {
        guard !entries.isEmpty else { return "No shots yet." }
        var lines = ["Porotos tile counter results", ""]
        var detectedTiles = 0
        var agreeing = 0
        for entry in entries {
            lines.append(
                "Shot \(entry.shot) [\(entry.field)] \(entry.millis) ms, \(entry.doubts) doubt(s)"
            )
            lines.append("  detected:  \(describe(entry.detected))")
            lines.append("  corrected: \(describe(entry.corrected))")
            for group in TileGroup.allCases {
                detectedTiles += entry.corrected[group]
                agreeing += min(entry.detected[group], entry.corrected[group])
            }
        }
        lines.append("")
        let percent = detectedTiles == 0 ? 100 : Int((Double(agreeing) / Double(detectedTiles) * 100).rounded())
        lines.append("Tiles right without corrections: \(agreeing)/\(detectedTiles) (\(percent)%)")
        return lines.joined(separator: "\n")
    }

    private static func describe(_ counts: TileCounts) -> String {
        let parts = TileGroup.allCases.map { "\($0.logKey)=\(counts[$0])" }
        return parts.joined(separator: " ") + " | tiles=\(counts.tiles) points=\(counts.points)"
    }
}
