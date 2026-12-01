import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// A seat being dragged on the New Match screen: its block and position in the `Lineup`.
struct RosterSeatDrag: Codable, Transferable {
    var block: Int
    var index: Int

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
    }
}

/// The inline roster of the New Match screens (SPEC §5.2): who is at the table (a list in
/// Turn order, or one block per Team), the saved Players as chips, "+ Nuevo" to add one in
/// place and "Repetir una partida". It is made of `Section`s, to be placed in the screen's
/// `Form`.
struct PlayerRoster: View {
    @Binding var lineup: Lineup<Player>
    /// The Game, to find its earlier Matches.
    var kind: GameKind
    /// The name of each block when there are several (Teams).
    var blockTitles: [String] = []
    /// Extra content at the top of a block, such as the Team name field.
    var blockHeader: ((Int) -> AnyView)?
    /// Called after "Repetir una partida" loads a lineup (for example, to take its Team names).
    var onLoadRecent: ((RecentLineup) -> Void)?

    @Environment(\.modelContext) private var context
    @Query private var allPlayers: [Player]
    @State private var recents: [RecentLineup] = []
    /// The lineup the screen opened with: "Repetir una partida" offers other ones.
    @State private var initialBlocks: [[Player]]
    @State private var isAdding = false
    @State private var newName = ""
    @State private var showsAll = false
    @FocusState private var addFocused: Bool

    /// How many saved Players show as chips before "Ver todos".
    static let visibleChips = 12

    init(
        lineup: Binding<Lineup<Player>>,
        kind: GameKind,
        blockTitles: [String] = [],
        blockHeader: ((Int) -> AnyView)? = nil,
        onLoadRecent: ((RecentLineup) -> Void)? = nil
    ) {
        _lineup = lineup
        self.kind = kind
        self.blockTitles = blockTitles
        self.blockHeader = blockHeader
        self.onLoadRecent = onLoadRecent
        _initialBlocks = State(initialValue: lineup.wrappedValue.blocks)
    }

    // MARK: - Derived

    /// Every saved Player, most recently played first.
    private var ordered: [Player] {
        _ = allPlayers.count  // Redraw when a Player is added or deleted.
        return (try? Player.byMostRecentlyPlayed(in: context)) ?? allPlayers
    }

    private var seatedIDs: Set<PersistentIdentifier> {
        Set(lineup.all.map(\.persistentModelID))
    }

    private var chips: [Player] {
        let query = isAdding ? newName : ""
        let matching = ordered.filter { PlayerName.matches($0.name, query: query) }
        if query.isEmpty, !showsAll { return Array(matching.prefix(Self.visibleChips)) }
        return matching
    }

    private var hasMoreChips: Bool {
        !(isAdding && !newName.isEmpty) && ordered.count > Self.visibleChips
    }

    private var rematches: [RecentLineup] {
        let shaped = recents.filter { $0.isTeams == !lineup.isList }
        let picks = RosterRematch.picks(
            recents: shaped.map(\.blocks),
            current: initialBlocks,
            blockCount: lineup.blocks.count,
            capacity: lineup.capacity
        )
        return picks.map { shaped[$0] }
    }

    private func title(_ block: Int) -> String {
        lineup.isList ? "En la mesa" : (blockTitles.indices.contains(block) ? blockTitles[block] : "Equipo \(block + 1)")
    }

    // MARK: - Body

    var body: some View {
        Group {
            ForEach(lineup.blocks.indices, id: \.self) { block in
                seatsSection(block)
            }
            chipsSection
            if !rematches.isEmpty {
                rematchSection
            }
        }
        .onAppear { recents = (try? Match.recentLineups(kind, in: context)) ?? [] }
        .sheet(isPresented: $showsAll) {
            PlayerPicker(excluded: seatedIDs) { player in
                withAnimation { _ = lineup.seat(player) }
            }
        }
    }

    // MARK: - At the table

    private func seatsSection(_ block: Int) -> some View {
        Section {
            if let blockHeader {
                blockHeader(block)
            }
            ForEach(Array(lineup.blocks[block].enumerated()), id: \.element) { index, player in
                seatRow(player, block: block, index: index)
            }
            if lineup.isList ? lineup.count == 0 : lineup.blocks[block].count < lineup.capacity {
                placeholder(block)
            }
            if lineup.isList, lineup.count > 1 {
                Button {
                    withAnimation { lineup.shuffle() }
                } label: {
                    Label("Sortear", systemImage: "shuffle")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityHint("Mezcla el orden de los turnos")
            }
        } header: {
            Text(title(block))
        }
    }

    private func placeholder(_ block: Int) -> some View {
        Text(lineup.isList ? "Tocá un nombre para sumarlo a la mesa" : "Lugar libre")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .dropDestination(for: RosterSeatDrag.self) { items, _ in
                drop(items.first, onBlock: block, before: nil)
            }
    }

    private func seatRow(_ player: Player, block: Int, index: Int) -> some View {
        let turn = lineup.turn(of: player)
        return HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            if let turn {
                Text("\(turn)")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .layoutPriority(2)
                    .accessibilityHidden(true)
            }
            PlayerAvatar(name: player.name)
            Text(player.name)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
            Button {
                withAnimation { _ = lineup.unseat(player) }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .draggable(RosterSeatDrag(block: block, index: index))
        .dropDestination(for: RosterSeatDrag.self) { items, _ in
            drop(items.first, onBlock: block, before: player)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(turn.map { "\(player.name), turno \($0)" } ?? "\(player.name), \(title(block))")
        .accessibilityActions {
            seatActions(player, block: block, index: index)
        }
    }

    /// Everything a drag can do, as accessibility actions (no hidden gestures, SPEC §8).
    @ViewBuilder
    private func seatActions(_ player: Player, block: Int, index: Int) -> some View {
        if lineup.isList {
            if index > 0 {
                Button("Subir") { withAnimation { _ = lineup.nudge(player, by: -1) } }
            }
            if index < lineup.blocks[block].count - 1 {
                Button("Bajar") { withAnimation { _ = lineup.nudge(player, by: 1) } }
            }
        } else {
            ForEach(lineup.blocks.indices.filter { $0 != block }, id: \.self) { other in
                Button("Pasar a \(title(other))") {
                    withAnimation { _ = lineup.move(player, toBlock: other, before: lineup.blocks[other].last) }
                }
            }
            if index > 0 {
                Button("Subir") { withAnimation { _ = lineup.nudge(player, by: -1) } }
            }
            if index < lineup.blocks[block].count - 1 {
                Button("Bajar") { withAnimation { _ = lineup.nudge(player, by: 1) } }
            }
        }
        Button("Quitar de la mesa") { withAnimation { _ = lineup.unseat(player) } }
    }

    private func drop(_ item: RosterSeatDrag?, onBlock block: Int, before target: Player?) -> Bool {
        guard let item,
              lineup.blocks.indices.contains(item.block),
              lineup.blocks[item.block].indices.contains(item.index)
        else { return false }
        let player = lineup.blocks[item.block][item.index]
        return withAnimation { lineup.move(player, toBlock: block, before: target) }
    }

    // MARK: - Chips

    private var chipsSection: some View {
        Section {
            FlowLayout(spacing: 8) {
                ForEach(chips) { player in
                    chip(player)
                }
                if isAdding {
                    addField
                } else {
                    newChip
                }
                if hasMoreChips && !showsAll {
                    Button {
                        showsAll = true
                    } label: {
                        Text("Ver todos (\(ordered.count))")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.brand)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
            if ordered.isEmpty && !isAdding {
                Text("Todavía no hay jugadores guardados. Tocá «Nuevo» y escribí un nombre.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Jugadores")
        }
    }

    private func chip(_ player: Player) -> some View {
        let position = lineup.position(of: player)
        let turn = lineup.turn(of: player)
        let seated = position != nil
        let blocked = !seated && lineup.isFull
        return Button {
            withAnimation(.snappy) { lineup.toggle(player) }
        } label: {
            HStack(spacing: 8) {
                PlayerAvatar(name: player.name)
                Text(player.name)
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
                if seated {
                    seatBadge(turn: turn)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .frame(minHeight: 44)
            .background(seated ? Color.brand.opacity(0.14) : Color(.tertiarySystemFill), in: Capsule())
            .overlay(Capsule().strokeBorder(seated ? Color.brand : Color.clear, lineWidth: 2))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(blocked)
        .accessibilityLabel(player.name)
        .accessibilityValue(chipValue(seated: seated, turn: turn, block: position?.block, blocked: blocked))
        .accessibilityHint(seated ? "Tocá para sacarlo de la mesa" : "Tocá para sentarlo en la mesa")
    }

    private func chipValue(seated: Bool, turn: Int?, block: Int?, blocked: Bool) -> String {
        if let turn { return "en la mesa, turno \(turn)" }
        if let block { return "en la mesa, \(title(block))" }
        return blocked ? "no está en la mesa, la mesa está llena" : "no está en la mesa"
    }

    @ViewBuilder
    private func seatBadge(turn: Int?) -> some View {
        Group {
            if let turn {
                Text("\(turn)")
                    .font(.footnote.weight(.bold).monospacedDigit())
            } else {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
            }
        }
        .foregroundStyle(Color.onBrand)
        .frame(minWidth: 22, minHeight: 22)
        .background(Color.brandFill, in: Circle())
        .accessibilityHidden(true)
    }

    private var newChip: some View {
        Button {
            isAdding = true
            addFocused = true
        } label: {
            Label("Nuevo", systemImage: "plus")
                .font(.body.weight(.medium))
                .foregroundStyle(Color.brand)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .overlay(Capsule().strokeBorder(Color.brand, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Nuevo jugador")
    }

    /// What confirming the typed name would do: the Player to seat, or a name to create.
    private var typed: PlayerPickerOptions {
        PlayerPickerOptions(players: ordered, query: newName, excluded: seatedIDs)
    }

    private var canConfirm: Bool {
        let options = typed
        if options.nameToAdd != nil { return true }
        return options.players.first.map { PlayerName.isSame($0.name, newName) } ?? false
    }

    private var addField: some View {
        HStack(spacing: 4) {
            TextField("Nombre", text: $newName)
                .focused($addFocused)
                .submitLabel(.done)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .frame(minWidth: 120, minHeight: 44)
                .padding(.leading, 14)
                .onSubmit(confirmNew)
                .onChange(of: newName) { _, value in
                    let limited = PlayerName.limited(value)
                    if limited != value { newName = limited }
                }
            Button(action: confirmNew) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(canConfirm ? Color.brand : Color.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canConfirm)
            .accessibilityLabel("Agregar a la mesa")
            Button(action: closeAdd) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar")
        }
        .frame(minWidth: 220)
        .background(Color(.tertiarySystemFill), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.brand, lineWidth: 2))
    }

    /// Creates the Player (or finds the one with that name, SPEC §3.3) and seats them.
    private func confirmNew() {
        let options = typed
        let player: Player?
        if let name = options.nameToAdd {
            player = try? Player.add(named: name, in: context)
        } else {
            player = options.players.first.flatMap { PlayerName.isSame($0.name, newName) ? $0 : nil }
        }
        guard let player else { return }
        withAnimation(.snappy) { _ = lineup.seat(player) }
        newName = ""
        if lineup.isFull {
            closeAdd()
        } else {
            addFocused = true
        }
    }

    private func closeAdd() {
        newName = ""
        isAdding = false
        addFocused = false
    }

    // MARK: - Repetir una partida

    private var rematchSection: some View {
        Section {
            ForEach(rematches, id: \.date) { recent in
                Button {
                    withAnimation { load(recent) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(RosterRematch.summary(blocks: recent.blocks.map { $0.map(\.name) }))
                            .foregroundStyle(Color.primary)
                        Text(recent.date, format: .relative(presentation: .named))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .environment(\.locale, Locale(identifier: "es_AR"))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("Sienta a estos jugadores en este orden")
            }
        } header: {
            Text("Repetir una partida")
        }
    }

    private func load(_ recent: RecentLineup) {
        lineup = Lineup(blocks: recent.blocks, capacity: lineup.capacity, fill: lineup.fill)
        onLoadRecent?(recent)
    }
}
