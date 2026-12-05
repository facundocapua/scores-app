import Foundation
import SwiftData

/// Version 1 of the stored data: the models as shipped in TestFlight. They are the live
/// classes. When a future change needs a migration, freeze these as nested snapshots here and
/// add `SchemaV2` plus a stage to `PorotosMigrationPlan` (ADR 0004).
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Match.self, Participant.self, Seat.self, Player.self] }
}

/// No stages yet: there is only one version. It exists so future versions have a plan to join.
enum PorotosMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// The app's SwiftData container. Everything stays on the device: no iCloud, no network.
enum Store {
    static let schema = Schema(versionedSchema: SchemaV1.self)

    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: PorotosMigrationPlan.self, configurations: configuration)
    }

    // MARK: - Opening at launch

    /// UserDefaults key: set when the previous store could not be opened and was set aside.
    static let setAsideNoticeKey = "porotos.storeSetAsideNotice"

    /// Opens the store. If it can't be opened, moves its files aside (renamed with a timestamp,
    /// never deleted) and opens a fresh one, so the app still launches.
    static func openOrRecover(
        at url: URL = ModelConfiguration(schema: schema).url,
        defaults: UserDefaults = .standard,
        now: Date = .now
    ) -> ModelContainer {
        if let opened = try? container(url: url) { return opened }
        defaults.set(true, forKey: setAsideNoticeKey)
        if (try? setAside(storeAt: url, now: now)) != nil, let fresh = try? container(url: url) {
            return fresh
        }
        // Not even a fresh store opens (for example, no disk space): run in memory.
        return try! container(inMemory: true)
    }

    /// Renames the store file and its `-wal` / `-shm` companions to `<name>.unreadable-<stamp>`.
    static func setAside(storeAt url: URL, now: Date = .now) throws {
        let stamp = Int(now.timeIntervalSince1970)
        let manager = FileManager.default
        for suffix in ["", "-wal", "-shm"] {
            let file = URL(fileURLWithPath: url.path + suffix)
            guard manager.fileExists(atPath: file.path) else { continue }
            let target = URL(fileURLWithPath: url.path + suffix + ".unreadable-\(stamp)")
            try manager.moveItem(at: file, to: target)
        }
    }
}
