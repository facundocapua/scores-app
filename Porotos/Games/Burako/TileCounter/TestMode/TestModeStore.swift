import Foundation
import UIKit

/// "Modo prueba del contador": everything here exists to measure the recognizer and is meant to
/// be deleted with the rest of this folder. With the switch off nothing is written anywhere.
enum CounterTestMode {
    static let defaultsKey = "counterTestMode"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }
}

/// Shots and the log live in an app folder (never the camera roll), to be shared by hand.
enum TestModeStore {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CounterTestMode", isDirectory: true)
    }

    private static var logURL: URL { folder.appendingPathComponent("log.json") }

    /// Saves the frozen frame and what was read on it.
    static func save(image: UIImage, shot: TileShot, field: String) {
        guard CounterTestMode.isOn else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = Int(Date().timeIntervalSince1970)
        let name = "shot-\(stamp)-\(field)-\(shot.id)"
        try? image.jpegData(compressionQuality: 0.85)?.write(to: folder.appendingPathComponent(name + ".jpg"))
        try? JSONEncoder().encode(shot).write(to: folder.appendingPathComponent(name + ".json"))
    }

    static func append(_ entries: [CounterLogEntry]) {
        guard CounterTestMode.isOn, !entries.isEmpty else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let all = (loadLog() + entries)
        try? JSONEncoder().encode(all).write(to: logURL)
    }

    static func loadLog() -> [CounterLogEntry] {
        guard let data = try? Data(contentsOf: logURL) else { return [] }
        return (try? JSONDecoder().decode([CounterLogEntry].self, from: data)) ?? []
    }

    /// Files to hand to the share sheet.
    static func exportURLs() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: folder)
    }
}
