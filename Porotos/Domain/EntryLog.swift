import Foundation

/// A Match's Entries, in order, plus the change history used by Undo.
///
/// Undo reverts the last change, without limit (SPEC §3.4): an added Entry is removed, and an
/// edited or removed Entry gets its previous value back. The history is stored with the Match,
/// so Undo keeps working after the app is reopened. It exists only for Undo: scores are
/// computed from `entries` (ADR 0001).
///
/// A reorder of the Participants (ADR 0002) is a change too: it relabels the Entries to the new
/// positions and can pin the Turn, so Undo puts back both the old positions and the old Turn.
struct EntryLog<Entry: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    private(set) var entries: [Entry] = []
    /// Where the Turn was pinned by the last reorder, if any (see `TurnAnchor`).
    private(set) var anchor: TurnAnchor?
    private var changes: [Change] = []

    private enum Change: Codable, Equatable, Sendable {
        case added
        case edited(index: Int, previous: Entry)
        case removed(index: Int, previous: Entry)
        /// `order[newPosition] == oldPosition`; the Entries and anchor from before are kept.
        case reordered(order: [Int], previousEntries: [Entry], previousAnchor: TurnAnchor?)
    }

    init() {}

    /// The stored format. Bump it only with a reader for the old one; a log written by a newer
    /// version than this one is refused instead of read wrongly and overwritten (ADR 0004).
    static var currentVersion: Int { 1 }

    private enum CodingKeys: String, CodingKey {
        case version, entries, anchor, changes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard version <= Self.currentVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .version, in: container,
                debugDescription: "Log version \(version) is newer than this app understands."
            )
        }
        entries = try container.decode([Entry].self, forKey: .entries)
        anchor = try container.decodeIfPresent(TurnAnchor.self, forKey: .anchor)
        changes = try container.decodeIfPresent([Change].self, forKey: .changes) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentVersion, forKey: .version)
        try container.encode(entries, forKey: .entries)
        try container.encodeIfPresent(anchor, forKey: .anchor)
        try container.encode(changes, forKey: .changes)
    }

    var canUndo: Bool { !changes.isEmpty }

    /// The number of changes Undo can revert: a change adds one and an Undo takes one away.
    var changeCount: Int { changes.count }

    /// What the last change did, so the screens can name it on the Undo affordances.
    enum LastChange: Equatable, Sendable {
        /// The Entry at `index` was added (it is the last one).
        case added(Entry, index: Int)
        case edited(from: Entry, to: Entry, index: Int)
        case removed(Entry, index: Int)
        case reordered
    }

    /// `nil` if there is nothing to undo.
    var lastChange: LastChange? {
        switch changes.last {
        case nil:
            return nil
        case .added:
            return entries.last.map { .added($0, index: entries.count - 1) }
        case let .edited(index, previous):
            return entries.indices.contains(index) ? .edited(from: previous, to: entries[index], index: index) : nil
        case let .removed(index, previous):
            return .removed(previous, index: index)
        case .reordered:
            return .reordered
        }
    }

    mutating func add(_ entry: Entry) {
        entries.append(entry)
        changes.append(.added)
    }

    /// Replaces an earlier Entry (a Generala cell, a Burako Hand).
    mutating func edit(at index: Int, with newEntry: Entry) {
        precondition(entries.indices.contains(index), "No Entry at \(index)")
        let previous = entries[index]
        guard previous != newEntry else { return }
        entries[index] = newEntry
        changes.append(.edited(index: index, previous: previous))
    }

    /// Removes an earlier Entry (for example, clearing a Generala cell).
    mutating func remove(at index: Int) {
        precondition(entries.indices.contains(index), "No Entry at \(index)")
        let previous = entries.remove(at: index)
        changes.append(.removed(index: index, previous: previous))
    }

    /// The order of the last change if it was a reorder (`order[newPosition] == oldPosition`),
    /// so the Match can put its Participants back when that change is undone.
    var lastReorder: [Int]? {
        if case let .reordered(order, _, _)? = changes.last { order } else { nil }
    }

    /// Moves the Participants: `order[newPosition]` is the position each one had before.
    /// `relabel` rewrites an Entry's Participant from the old position to the new one, given the
    /// map `newPosition[oldPosition]`. `rolling` is the new position of whoever has the Turn;
    /// it is pinned at the current end of the log so the Turn doesn't jump.
    mutating func reorder(_ order: [Int], rolling: Int?, relabel: (Entry, _ newPosition: [Int]) -> Entry) {
        var newPosition = Array(repeating: 0, count: order.count)
        for (new, old) in order.enumerated() { newPosition[old] = new }
        changes.append(.reordered(order: order, previousEntries: entries, previousAnchor: anchor))
        entries = entries.map { relabel($0, newPosition) }
        anchor = rolling.map { TurnAnchor(entryCount: entries.count, participant: $0) }
    }

    /// Reverts the last change. Returns `false` if there was nothing to undo.
    @discardableResult
    mutating func undo() -> Bool {
        guard let last = changes.popLast() else { return false }
        switch last {
        case .added:
            entries.removeLast()
        case let .edited(index, previous):
            entries[index] = previous
        case let .removed(index, previous):
            entries.insert(previous, at: index)
        case let .reordered(_, previousEntries, previousAnchor):
            entries = previousEntries
            anchor = previousAnchor
        }
        return true
    }
}

/// Pins whose Turn it is after the first `entryCount` Entries, so a reorder doesn't make the
/// Turn jump. The replay of the Turn resumes from there following the new order.
struct TurnAnchor: Codable, Equatable, Sendable {
    var entryCount: Int
    var participant: Int
}
