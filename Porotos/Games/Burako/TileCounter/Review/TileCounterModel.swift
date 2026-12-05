import CoreGraphics
import Observation
import UIKit

/// A frame handed across threads; images are immutable once made.
struct FrozenFrame: @unchecked Sendable {
    var image: CGImage
}

/// The state of one counting session for one field: shots, doubts and the tally. Frames live
/// only here, in memory, and go away with the session (SPEC §4.3).
@MainActor @Observable
final class TileCounterModel {
    enum Phase { case camera, review }

    let fieldTitle: String
    var phase: Phase = .camera
    private(set) var tally = TileTally()
    private(set) var frames: [Int: UIImage] = [:]
    private(set) var isAnalyzing = false
    var selectedShot = 0
    private var nextShot = 0
    private var millis: [Int: Int] = [:]
    private let store: TestModeStore

    init(fieldTitle: String, store: TestModeStore = .shared) {
        self.fieldTitle = fieldTitle
        self.store = store
    }

    /// Read live: the switch can change while a session is open.
    var isTestMode: Bool { store.isEnabled() }

    /// Test mode: saves a full-resolution still without recognizing it. Returns how many photos
    /// are saved now, or nil if nothing was written.
    func savePhotoOnly(_ frame: FrozenFrame) async -> Int? {
        let store = store
        return await Task.detached(priority: .userInitiated) {
            store.savePhoto(frame.image, field: "foto") == nil ? nil : store.photoCount()
        }.value
    }

    /// Freezes a frame: recognizes it off the main thread and opens the review.
    func addShot(_ frame: FrozenFrame) async {
        isAnalyzing = true
        // Test mode: the full-resolution still goes to disk first, whatever happens next.
        let store = store
        let field = fieldTitle
        let saving = Task.detached(priority: .utility) { store.savePhoto(frame.image, field: field) }
        let outcome = await Task.detached(priority: .userInitiated) { TileRecognizer.recognize(frame.image) }.value
        let id = nextShot
        nextShot += 1
        let shot = TileShot(id: id, tiles: outcome.tiles)
        let image = Self.downscaled(frame.image, maxSide: 1280)
        frames[id] = image
        millis[id] = outcome.millis
        tally.add(shot)
        selectedShot = id
        if let stem = await saving.value {
            store.saveReading(
                SavedReading(field: field, savedAt: Date(), imageWidth: frame.image.width,
                             imageHeight: frame.image.height, millis: outcome.millis, shot: shot),
                stem: stem
            )
        }
        isAnalyzing = false
        phase = .review
    }

    func resolve(tile: Int, inShot shot: Int, as resolution: TileResolution) {
        tally.resolve(tile: tile, inShot: shot, as: resolution)
    }

    func reopen(tile: Int, inShot shot: Int) { tally.reopen(tile: tile, inShot: shot) }

    func step(_ group: TileGroup, by delta: Int) { tally.step(group, by: delta) }

    /// Detected against corrected, one entry per shot (test mode). The +/- adjustments belong
    /// to the last shot.
    var logEntries: [CounterLogEntry] {
        tally.shots.enumerated().map { index, shot in
            var corrected = shot.counts
            if index == tally.shots.count - 1 {
                for group in TileGroup.allCases { corrected[group] = corrected[group] + (tally.counts[group] - tally.found[group]) }
            }
            return CounterLogEntry(
                field: fieldTitle, shot: shot.id + 1, detected: shot.detectedCounts,
                doubts: shot.tiles.filter { if case .doubt = $0.state { true } else { false } }.count,
                corrected: corrected, millis: millis[shot.id] ?? 0
            )
        }
    }

    /// Writes the log when the user confirms (test mode only).
    func recordLog() { store.append(logEntries) }

    private static func downscaled(_ image: CGImage, maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / CGFloat(max(image.width, image.height)))
        let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
