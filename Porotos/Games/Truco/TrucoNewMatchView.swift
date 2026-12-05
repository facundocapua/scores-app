import SwiftData
import SwiftUI

/// The New Match screen for Truco (SPEC §5.2): the two Team names, "Agregar Jugadores" as a
/// secondary action that opens the inline roster with a block per Team, the 15/30 segmented control and "Empezar" fixed at the bottom. It
/// preloads the setup it is given (the remembered one, or a Rematch's).
struct TrucoNewMatchView: View {
    var onStart: (Match) -> Void
    var onCancel: () -> Void

    @Environment(\.modelContext) private var context
    @State private var names: [String]
    @State private var lineup: Lineup<Player>
    @State private var target: Int
    @State private var showingRules = false
    @State private var showsPlayers: Bool

    /// Most Truco formats go up to 3 against 3.
    private static let playersPerTeam = 3

    init(setup: MatchSetup<Truco.Variant>, onStart: @escaping (Match) -> Void, onCancel: @escaping () -> Void) {
        self.onStart = onStart
        self.onCancel = onCancel
        let drafts = (0..<2).map { setup.participants.indices.contains($0) ? setup.participants[$0] : Truco.initialParticipants[$0] }
        let players = drafts.map { $0.players.compactMap { $0 } }
        _names = State(initialValue: drafts.enumerated().map { $1.teamName ?? Truco.teamNames[$0] })
        _lineup = State(initialValue: Lineup(blocks: players, capacity: Self.playersPerTeam, fill: .balanced))
        _target = State(initialValue: setup.variant.target)
        _showsPlayers = State(initialValue: players.contains { !$0.isEmpty })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Equipos") {
                    ForEach(0..<2, id: \.self) { team in
                        TextField(Truco.teamNames[team], text: nameBinding(team))
                            .submitLabel(.done)
                    }
                    if !showsPlayers {
                        Button("Agregar Jugadores") { showsPlayers = true }
                    }
                }

                if showsPlayers {
                    PlayerRoster(
                        lineup: $lineup,
                        kind: .truco,
                        blockTitles: (0..<2).map { resolvedName($0) },
                        onLoadRecent: { recent in
                            for (team, name) in recent.teamNames.enumerated() where names.indices.contains(team) {
                                names[team] = name ?? ""
                            }
                        }
                    )
                }

                Section("Variante") {
                    Picker("Puntos", selection: $target) {
                        ForEach(Truco.Variant.all, id: \.target) { option in
                            Text("A \(option.target)").tag(option.target)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            .rosterReorderable()
            .navigationTitle("Truco")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar", action: onCancel)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reglas", systemImage: "book") { showingRules = true }
                }
            }
            .sheet(isPresented: $showingRules) { RulesSheet(kind: .truco, variant: nil) }
            .safeAreaInset(edge: .bottom) {
                Button(action: start) {
                    Text("Empezar")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                // The red fill carries light text in both modes (the dark-mode brand tint is for text).
                .tint(Color.brandFill)
                .controlSize(.large)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.bar)
                .disabled(!Truco.canStart(with: drafts))
            }
        }
    }

    private var drafts: [ParticipantDraft] {
        (0..<2).map { team in
            .team(resolvedName(team), players: lineup.blocks.indices.contains(team) ? lineup.blocks[team] : [])
        }
    }

    private func resolvedName(_ team: Int) -> String {
        TeamName.resolved(names[team], default: Truco.teamNames[team])
    }

    private func nameBinding(_ team: Int) -> Binding<String> {
        Binding(
            get: { names[team] },
            set: { names[team] = TeamName.limited($0) }
        )
    }

    private func start() {
        do {
            let match = try Match.create(Truco.self, variant: Truco.Variant(target: target), participants: drafts, in: context)
            onStart(match)
        } catch {
            assertionFailure("Could not create the Match: \(error)")
        }
    }
}

#Preview {
    TrucoNewMatchView(
        setup: MatchSetup(variant: Truco.standardVariant, participants: Truco.initialParticipants),
        onStart: { _ in },
        onCancel: {}
    )
    .modelContainer(try! Store.container(inMemory: true))
}
