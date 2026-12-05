import Foundation

/// Who sits where on the New Match screen (SPEC §5.2): a single list in Turn order (Generala,
/// individual Burako) or two Teams of limited size (Truco, Burako in Pairs). Pure logic, so
/// it can be tested without persistence.
struct Lineup<Element: Hashable>: Equatable {
    /// Where a tap seats a Player when there are several blocks.
    enum Fill: Equatable {
        /// In the first block with room (Pairs: 1 and 2 against 3 and 4).
        case firstFree
        /// In the block with fewer Players, the first one on a tie (Truco: one each, in turn).
        case balanced
    }

    private(set) var blocks: [[Element]]
    /// How many Players fit in each block.
    let capacity: Int
    let fill: Fill

    /// Blocks are cut to `capacity` and a repeated element is kept only once.
    init(blocks: [[Element]], capacity: Int, fill: Fill = .firstFree) {
        var seen = Set<Element>()
        self.blocks = blocks.map { block in
            Array(block.filter { seen.insert($0).inserted }.prefix(capacity))
        }
        self.capacity = capacity
        self.fill = fill
    }

    /// A single list in Turn order.
    static func list(_ elements: [Element], capacity: Int) -> Lineup {
        Lineup(blocks: [elements], capacity: capacity)
    }

    // MARK: - Reading

    /// Everyone seated, block by block.
    var all: [Element] { blocks.flatMap { $0 } }
    var count: Int { all.count }
    var isList: Bool { blocks.count == 1 }
    /// No seat is left anywhere.
    var isFull: Bool { blocks.allSatisfy { $0.count >= capacity } }

    func contains(_ element: Element) -> Bool {
        position(of: element) != nil
    }

    func position(of element: Element) -> (block: Int, index: Int)? {
        for (block, members) in blocks.enumerated() {
            if let index = members.firstIndex(of: element) { return (block, index) }
        }
        return nil
    }

    /// The Turn number (starting at 1) in a list; `nil` if not seated or with several blocks.
    func turn(of element: Element) -> Int? {
        guard isList, let position = position(of: element) else { return nil }
        return position.index + 1
    }

    // MARK: - Seating

    /// Seats the element in the first free spot. Returns `false` if it was already seated
    /// or there is no room.
    @discardableResult
    mutating func seat(_ element: Element) -> Bool {
        guard !contains(element) else { return false }
        let open = blocks.indices.filter { blocks[$0].count < capacity }
        let target: Int?
        switch fill {
        case .firstFree: target = open.first
        case .balanced: target = open.min { blocks[$0].count < blocks[$1].count }
        }
        guard let target else { return false }
        blocks[target].append(element)
        return true
    }

    @discardableResult
    mutating func unseat(_ element: Element) -> Bool {
        guard let position = position(of: element) else { return false }
        blocks[position.block].remove(at: position.index)
        return true
    }

    /// A tap on a chip: seats the element, or removes it if it was seated.
    mutating func toggle(_ element: Element) {
        if !unseat(element) { seat(element) }
    }

    /// Moves a seated element to `block`, into the place of `target` (or at the end). In the
    /// same block it reorders. In another block with no room it swaps with `target`; without
    /// a `target` nothing moves. Returns whether something changed.
    @discardableResult
    mutating func move(_ element: Element, toBlock block: Int, before target: Element? = nil) -> Bool {
        guard blocks.indices.contains(block), let source = position(of: element), element != target else { return false }
        let targetPosition = target.flatMap { position(of: $0) }
        let destinationIndex = targetPosition.flatMap { $0.block == block ? $0.index : nil }

        if source.block == block {
            blocks[block].remove(at: source.index)
            blocks[block].insert(element, at: min(destinationIndex ?? blocks[block].count, blocks[block].count))
            return true
        }
        if blocks[block].count < capacity {
            blocks[source.block].remove(at: source.index)
            blocks[block].insert(element, at: min(destinationIndex ?? blocks[block].count, blocks[block].count))
            return true
        }
        guard let destinationIndex else { return false }
        let displaced = blocks[block][destinationIndex]
        blocks[block][destinationIndex] = element
        blocks[source.block][source.index] = displaced
        return true
    }

    /// Moves one place up or down in its block. Returns whether something changed.
    @discardableResult
    mutating func nudge(_ element: Element, by offset: Int) -> Bool {
        guard let position = position(of: element) else { return false }
        let members = blocks[position.block]
        let destination = position.index + offset
        guard members.indices.contains(destination) else { return false }
        return move(element, toBlock: position.block, before: members[destination])
    }

    /// Reorders one block the way `onMove` reports it: the rows at `source` go before the row
    /// at `destination` (an index of the block before the move, as `Array.move` takes it).
    mutating func reorder(block: Int, fromOffsets source: IndexSet, toOffset destination: Int) {
        guard blocks.indices.contains(block) else { return }
        blocks[block].move(fromOffsets: source, toOffset: destination)
    }

    /// Draws the Turn order: reorders the list at random. It always changes the order when
    /// there are two or more Players. Does nothing with several blocks.
    mutating func shuffle<G: RandomNumberGenerator>(using generator: inout G) {
        guard isList, blocks[0].count > 1 else { return }
        let original = blocks[0]
        var shuffled = original.shuffled(using: &generator)
        if shuffled == original { shuffled.append(shuffled.removeFirst()) }
        blocks[0] = shuffled
    }

    mutating func shuffle() {
        var generator = SystemRandomNumberGenerator()
        shuffle(using: &generator)
    }

    // MARK: - Changing shape

    /// The same Players in two blocks: 1 and 2 against 3 and 4 (SPEC §5.2).
    func asPairs(capacity: Int = 2) -> Lineup {
        let players = all
        return Lineup(
            blocks: [Array(players.prefix(capacity)), Array(players.dropFirst(capacity).prefix(capacity))],
            capacity: capacity
        )
    }

    /// The same Players in a single list.
    func asList(capacity: Int) -> Lineup {
        Lineup(blocks: [all], capacity: capacity)
    }
}

/// Which earlier Matches are offered under "Repetir una partida" (SPEC §5.2).
enum RosterRematch {
    /// Indices into `recents` (newest first) of the lineups worth offering: the shape of the
    /// screen (`blockCount`), at least one Player, within `capacity`, different from `current`
    /// and from each other. At most `limit`.
    static func picks<Element: Hashable>(
        recents: [[[Element]]],
        current: [[Element]],
        blockCount: Int,
        capacity: Int,
        limit: Int = 3
    ) -> [Int] {
        var offered: [[[Element]]] = [current]
        var result: [Int] = []
        for (index, recent) in recents.enumerated() {
            guard result.count < limit else { break }
            guard recent.count == blockCount,
                  recent.allSatisfy({ $0.count <= capacity }),
                  recent.contains(where: { !$0.isEmpty }),
                  !offered.contains(recent)
            else { continue }
            offered.append(recent)
            result.append(index)
        }
        return result
    }

    /// "Fer, Gabi y Nico", or "Fer y Gabi contra Nico y Lu" with teams.
    static func summary(blocks: [[String]]) -> String {
        let formatter = ListFormatter()
        formatter.locale = Locale(identifier: "es_AR")
        let parts = blocks.filter { !$0.isEmpty }.map { formatter.string(from: $0) ?? $0.joined(separator: ", ") }
        return parts.joined(separator: " contra ")
    }
}
