import SwiftData
import SwiftUI

/// What the Player picker shows for a search (SPEC §5.2). Kept apart from the view so it can
/// be tested.
struct PlayerPickerOptions {
    /// The Players to choose from: the exact match first, then those who played most
    /// recently. Those already in the Match are left out.
    var players: [Player]
    /// The name for "Agregar «Nombre»", which creates the Player and picks them. `nil` when
    /// nothing is typed or the name is taken (then the existing Player is offered instead,
    /// unless they are already in the Match).
    var nameToAdd: String?
    /// Why the list is empty, when it is and there is nothing to add (#38). `nil` otherwise.
    var emptyState: EmptyState?

    enum EmptyState: Equatable {
        /// No saved Players at all: the first time.
        case noPlayers
        /// Every saved Player is already in the Match (and nothing is typed).
        case everyoneSeated
        /// The typed name belongs to a Player who is already in the Match.
        case alreadySeated(String)
        /// Nothing saved matches what is typed.
        case noMatches
    }

    /// - Parameter players: every Player, most recently played first.
    init(players: [Player], query: String, excluded: Set<PersistentIdentifier>) {
        let available = players.filter { !excluded.contains($0.persistentModelID) }
        let found = available.filter { PlayerName.matches($0.name, query: query) }
        let cleaned = PlayerName.cleaned(PlayerName.limited(query))

        self.players = found
        self.nameToAdd = nil
        self.emptyState = nil
        defer {
            if self.players.isEmpty && self.nameToAdd == nil {
                self.emptyState = Self.reason(everyone: players, cleanedQuery: cleaned, excluded: excluded)
            }
        }
        guard !cleaned.isEmpty else { return }
        if let exact = players.first(where: { PlayerName.isSame($0.name, cleaned) }) {
            if !excluded.contains(exact.persistentModelID) {
                self.players = [exact] + found.filter { $0.persistentModelID != exact.persistentModelID }
            }
        } else {
            self.nameToAdd = cleaned
        }
    }

    private static func reason(everyone: [Player], cleanedQuery: String, excluded: Set<PersistentIdentifier>) -> EmptyState {
        if everyone.isEmpty { return .noPlayers }
        if cleanedQuery.isEmpty { return .everyoneSeated }
        if let exact = everyone.first(where: { PlayerName.isSame($0.name, cleanedQuery) }),
           excluded.contains(exact.persistentModelID) {
            return .alreadySeated(exact.name)
        }
        return .noMatches
    }
}

/// How a Player's seat reads aloud, for the chips and the picker rows: "en la mesa, turno 2".
enum SeatDescription {
    /// - Parameters:
    ///   - seated: whether the Player is at the table.
    ///   - turn: the Turn number, when the table is a list.
    ///   - blockTitle: the Team or pair, when the table has blocks.
    ///   - full: whether the table has no room left.
    static func value(seated: Bool, turn: Int?, blockTitle: String?, full: Bool) -> String {
        if seated {
            if let turn { return "en la mesa, turno \(turn)" }
            if let blockTitle { return "en la mesa, \(blockTitle)" }
            return "en la mesa"
        }
        return full ? "no está en la mesa, la mesa está llena" : "no está en la mesa"
    }
}

/// The reusable Player picker (SPEC §5.2): search, most recently played first, "Agregar
/// «Nombre»". It edits the table in place and stays open to pick several Players: a tap seats
/// or unseats, "Agregar" creates and seats, and "Listo" closes it.
struct PlayerPicker: View {
    /// The table the New Match screen is building.
    @Binding var lineup: Lineup<Player>
    /// The name of a block, when the table has several (Teams, pairs).
    var blockTitle: (Int) -> String = { _ in "" }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allPlayers: [Player]
    @State private var query = ""

    /// Seated Players stay in the list (checked), so nobody is excluded.
    private var options: PlayerPickerOptions {
        let ordered = (try? Player.byMostRecentlyPlayed(in: context)) ?? allPlayers
        return PlayerPickerOptions(players: ordered, query: query, excluded: [])
    }

    var body: some View {
        NavigationStack {
            let options = options
            List {
                if let name = options.nameToAdd {
                    Button {
                        add(name)
                    } label: {
                        Label("Agregar «\(name)»", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .disabled(lineup.isFull)
                }

                ForEach(options.players) { player in
                    row(player)
                }

                if lineup.isFull, !options.players.isEmpty || options.nameToAdd != nil {
                    Section {} footer: {
                        Text("La mesa está llena. Sacá a alguien para sumar a otro.")
                    }
                }
            }
            .overlay {
                if let state = options.emptyState {
                    emptyView(state)
                }
            }
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Buscar o agregar"
            )
            .autocorrectionDisabled()
            .textInputAutocapitalization(.words)
            .onChange(of: query) { _, newValue in
                let limited = PlayerName.limited(newValue)
                if limited != newValue { query = limited }
            }
            .onSubmit(of: .search) {
                if let name = options.nameToAdd {
                    add(name)
                } else if let first = options.players.first, PlayerName.isSame(first.name, query) {
                    withAnimation(.snappy) { lineup.toggle(first) }
                }
            }
            .navigationTitle("Elegir jugadores")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func row(_ player: Player) -> some View {
        let position = lineup.position(of: player)
        let turn = lineup.turn(of: player)
        let seated = position != nil
        let blocked = !seated && lineup.isFull
        return Button {
            withAnimation(.snappy) { lineup.toggle(player) }
        } label: {
            HStack(spacing: 12) {
                PlayerAvatar(name: player.name)
                Text(player.name)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if seated {
                    SeatBadge(turn: turn)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(blocked)
        .accessibilityLabel(player.name)
        .accessibilityValue(SeatDescription.value(
            seated: seated, turn: turn, blockTitle: position.map { blockTitle($0.block) }, full: lineup.isFull
        ))
        .accessibilityAddTraits(seated ? .isSelected : [])
    }

    @ViewBuilder
    private func emptyView(_ state: PlayerPickerOptions.EmptyState) -> some View {
        switch state {
        case .noPlayers:
            ContentUnavailableView(
                "Todavía no hay jugadores",
                systemImage: "person.badge.plus",
                description: Text("Escribí un nombre para agregar al primero.")
            )
        case .everyoneSeated:
            ContentUnavailableView(
                "Ya están todos en la mesa",
                systemImage: "person.3.fill",
                description: Text("Escribí un nombre para agregar a alguien nuevo.")
            )
        case .alreadySeated(let name):
            ContentUnavailableView(
                "\(name) ya está en la mesa",
                systemImage: "person.fill.checkmark",
                description: Text("Escribí otro nombre para agregar a alguien nuevo.")
            )
        case .noMatches:
            ContentUnavailableView.search(text: query)
        }
    }

    /// Creates the Player, seats them and clears the search for the next one.
    private func add(_ name: String) {
        guard !lineup.isFull else { return }
        do {
            let player = try Player.add(named: name, in: context)
            withAnimation(.snappy) { _ = lineup.seat(player) }
            query = ""
        } catch {
            assertionFailure("Could not add the Player: \(error)")
        }
    }
}

/// A stand-in for the New Match screen, to try the picker in isolation.
private struct PlayerPickerPreview: View {
    @State private var lineup = Lineup<Player>.list([], capacity: 6)
    @State private var picking = false

    var body: some View {
        NavigationStack {
            List {
                Section("En la mesa") {
                    ForEach(lineup.all) { Text($0.name) }
                }
                Button("Ver todos") { picking = true }
            }
            .navigationTitle("Nueva partida")
            .sheet(isPresented: $picking) {
                PlayerPicker(lineup: $lineup)
            }
        }
    }
}

#Preview("Player picker") {
    let container = try! Store.container(inMemory: true)
    for name in ["Facu", "Caro", "Ángel", "Beto", "Juli"] {
        container.mainContext.insert(Player(name: name))
    }
    return PlayerPickerPreview().modelContainer(container)
}

#Preview("Player picker, no Players") {
    PlayerPickerPreview().modelContainer(try! Store.container(inMemory: true))
}
