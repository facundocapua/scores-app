import CoreGraphics
import CoreTransferable
import Foundation
import ImageIO
import os
import UniformTypeIdentifiers

/// "Modo prueba del contador": everything here exists to measure the recognizer and is meant to
/// be deleted with the rest of this folder. With the switch off nothing is written anywhere.
enum CounterTestMode {
    static let defaultsKey = "counterTestMode"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }
}

/// What is saved next to each full-resolution photo: the reading the recognizer made of it.
struct SavedReading: Codable, Equatable, Sendable {
    var field: String
    var savedAt: Date
    var imageWidth: Int
    var imageHeight: Int
    var millis: Int
    var shot: TileShot
}

/// Photos, readings and the log live in an app folder (never the camera roll), to be shared by
/// hand. The folder and the switch are injectable so the flow can be tested.
struct TestModeStore: Sendable {
    var folder: URL
    var isEnabled: @Sendable () -> Bool

    static let shared = TestModeStore(folder: defaultFolder, isEnabled: { CounterTestMode.isOn })

    static var defaultFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CounterTestMode", isDirectory: true)
    }

    private static let logger = Logger(subsystem: "app.porotos", category: "CounterTestMode")

    private var logURL: URL { folder.appendingPathComponent("log.json") }

    /// Saves a full-resolution still as JPEG (quality 0.9, native size). Returns the file stem
    /// shared with its reading, or nil when test mode is off or the write failed.
    func savePhoto(_ image: CGImage, field: String) -> String? {
        guard isEnabled() else { return nil }
        let stem = Self.stem(field: field)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let data = Self.jpeg(image, quality: 0.9) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: folder.appendingPathComponent(stem + ".jpg"), options: .atomic)
            return stem
        } catch {
            Self.logger.error("Could not save photo: \(error.localizedDescription)")
            return nil
        }
    }

    /// Saves what was read on a photo saved with `savePhoto`.
    func saveReading(_ reading: SavedReading, stem: String) {
        guard isEnabled() else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(reading).write(to: folder.appendingPathComponent(stem + ".json"), options: .atomic)
        } catch {
            Self.logger.error("Could not save reading: \(error.localizedDescription)")
        }
    }

    func append(_ entries: [CounterLogEntry]) {
        guard isEnabled(), !entries.isEmpty else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(loadLog() + entries).write(to: logURL, options: .atomic)
        } catch {
            Self.logger.error("Could not append log: \(error.localizedDescription)")
        }
    }

    func loadLog() -> [CounterLogEntry] {
        guard let data = try? Data(contentsOf: logURL) else { return [] }
        return (try? JSONDecoder().decode([CounterLogEntry].self, from: data)) ?? []
    }

    /// How many photos are saved.
    func photoCount() -> Int {
        files().filter { $0.pathExtension == "jpg" }.count
    }

    func files() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return all.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func clear() {
        try? FileManager.default.removeItem(at: folder)
    }

    static func stem(field: String, now: Date = Date()) -> String {
        let millis = Int(now.timeIntervalSince1970 * 1000)
        let slug = String(field.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" })
        let unique = UUID().uuidString.prefix(4)
        return "shot-\(millis)-\(slug)-\(unique)"
    }

    static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

/// The whole folder as one .zip for the share sheet (NSFileCoordinator makes the zip).
struct TestModeArchive: Transferable {
    var folder: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .zip) { archive in
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent("Porotos-fotos-prueba.zip")
            try? FileManager.default.removeItem(at: temp)
            var failure: NSError?
            var copyError: Error?
            NSFileCoordinator().coordinate(readingItemAt: archive.folder, options: .forUploading, error: &failure) { zipped in
                do { try FileManager.default.copyItem(at: zipped, to: temp) } catch { copyError = error }
            }
            if let error = failure ?? copyError { throw error }
            return SentTransferredFile(temp)
        }
    }
}
