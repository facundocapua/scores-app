import SwiftUI

/// A Player's numbers (SPEC §5.6): overall, per Game, streaks and head-to-head. It uses the
/// system styling; the Game worlds are for the Matches only (DESIGN.md).
struct PlayerDetailView: View {
    let player: Player
    let stats: PlayerStats
    /// Names of the Players by id, for the head-to-head.
    let names: [UUID: String]

    @State private var name: String
    @State private var editing: PlayerEditor.Mode?
    @Environment(\.dismiss) private var dismiss

    init(player: Player, stats: PlayerStats, names: [UUID: String]) {
        self.player = player
        self.stats = stats
        self.names = names
        _name = State(initialValue: player.name)
    }

    private var rivals: [(name: String, record: HeadToHead)] {
        stats.headToHead
            .compactMap { id, record in names[id].map { (name: $0, record: record) } }
            .sorted { ($0.record.meetings, $1.name) > ($1.record.meetings, $0.name) }
    }

    var body: some View {
        List {
            if stats.overall.played == 0 {
                ContentUnavailableView(
                    "Todavía sin partidas terminadas",
                    systemImage: "chart.bar",
                    description: Text("Cuando termine una partida, acá van a aparecer sus números.")
                )
                .listRowBackground(Color.clear)
            } else {
                overall
                streaks
                games
                if !rivals.isEmpty { headToHead }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Editar") { editing = .edit(player) }
            }
        }
        .sheet(item: $editing, onDismiss: refreshName) { mode in
            PlayerEditor(mode: mode)
        }
    }

    /// After the sheet: follow a rename, or leave if the Player was deleted.
    private func refreshName() {
        if player.modelContext == nil {
            dismiss()
        } else {
            name = player.name
        }
    }

    private var overall: some View {
        Section("Resumen") {
            LabeledContent("Partidas", value: "\(stats.overall.played)")
            LabeledContent("Ganadas", value: "\(stats.overall.won)")
            if stats.overall.tied > 0 {
                LabeledContent("Empatadas", value: "\(stats.overall.tied)")
            }
            LabeledContent("Perdidas", value: "\(stats.overall.lost)")
            LabeledContent("Efectividad", value: PlayerStats.percent(stats.overall.winRate))
            if let last = stats.lastPlayed {
                LabeledContent("Última partida", value: History.shortDate(last))
            }
        }
    }

    private var streaks: some View {
        Section("Rachas") {
            LabeledContent("Racha actual", value: Self.streakText(stats.currentStreak))
            LabeledContent("Mejor racha", value: Self.streakText(stats.bestStreak))
        }
    }

    private var games: some View {
        Section("Por juego") {
            ForEach(GameKind.allCases, id: \.self) { kind in
                let record = stats.record(for: kind)
                LabeledContent(kind.displayName) {
                    Text(record.played == 0
                         ? "Sin partidas"
                         : "\(record.won) de \(record.played) · \(PlayerStats.percent(record.winRate))")
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var headToHead: some View {
        Section {
            ForEach(rivals, id: \.name) { rival in
                LabeledContent("vs \(rival.name)") {
                    Text("\(rival.record.wins) – \(rival.record.losses)")
                        .monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Contra \(rival.name)")
                .accessibilityValue("Ganó \(rival.record.wins), perdió \(rival.record.losses)")
            }
        } header: {
            Text("Cara a cara")
        } footer: {
            Text("Partidas en las que jugaron en lados distintos.")
        }
    }

    static func streakText(_ count: Int) -> String {
        count == 1 ? "1 victoria" : "\(count) victorias"
    }
}
