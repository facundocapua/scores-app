import SwiftData
import SwiftUI

/// The New Match screen for Generala (SPEC §5.2): 2 to 6 Players seated from the inline
/// roster, dragged or drawn ("Sortear") into Turn order, the "Generala servida gana" switch and
/// "Empezar" fixed at the bottom. It preloads the setup it is given (the remembered one, or a
/// Rematch's).
struct GeneralaNewMatchView: View {
    var onStart: (Match) -> Void
    var onCancel: () -> Void

    @Environment(\.modelContext) private var context
    @State private var lineup: Lineup<Player>
    @State private var servedGeneralaWins: Bool
    @State private var showingRules = false

    init(setup: MatchSetup<Generala.Variant>, onStart: @escaping (Match) -> Void, onCancel: @escaping () -> Void) {
        self.onStart = onStart
        self.onCancel = onCancel
        let players = setup.participants.compactMap { $0.players.compactMap { $0 }.first }
        _lineup = State(initialValue: .list(players, capacity: Generala.maximumPlayers))
        _servedGeneralaWins = State(initialValue: setup.variant.servedGeneralaWins)
    }

    private var drafts: [ParticipantDraft] {
        lineup.all.map { .player($0) }
    }

    var body: some View {
        NavigationStack {
            List {
                PlayerRoster(lineup: $lineup, kind: .generala)

                Section("Variante") {
                    Toggle("Generala servida gana", isOn: $servedGeneralaWins)
                }
            }
            .rosterReorderable()
            .navigationTitle("Generala")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar", action: onCancel)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reglas", systemImage: "book") { showingRules = true }
                }
            }
            .sheet(isPresented: $showingRules) { RulesSheet(kind: .generala, variant: nil) }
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
                .disabled(!Generala.canStart(with: drafts))
            }
        }
    }

    private func start() {
        do {
            let variant = Generala.Variant(servedGeneralaWins: servedGeneralaWins)
            let match = try Match.create(Generala.self, variant: variant, participants: drafts, in: context)
            onStart(match)
        } catch {
            assertionFailure("Could not create the Match: \(error)")
        }
    }
}

#Preview {
    GeneralaNewMatchView(
        setup: MatchSetup(variant: Generala.standardVariant, participants: Generala.initialParticipants),
        onStart: { _ in },
        onCancel: {}
    )
    .modelContainer(try! Store.container(inMemory: true))
}
