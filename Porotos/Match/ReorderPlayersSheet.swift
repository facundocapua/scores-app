import SwiftUI

/// "Cambiar el orden" (SPEC §6.4): the Players in a list with always-visible drag handles, a
/// "Sortear" button and Cancelar / Listo. Used by Generala and individual Burako. It only
/// edits a local copy of the order; `onDone` receives `order[newPosition] == oldPosition`
/// and the Match applies it (ADR 0002).
struct ReorderPlayersSheet: View {
    var names: [String]
    /// Who is rolling, for Generala: the note says they keep the Turn.
    var rollingName: String?
    var background: Color
    var tint: Color
    var onDone: ([Int]) -> Void

    @Environment(\.dismiss) private var dismiss
    /// Positions (before the change) in the order currently shown.
    @State private var order: [Int]

    init(names: [String], rollingName: String?, background: Color, tint: Color, onDone: @escaping ([Int]) -> Void) {
        self.names = names
        self.rollingName = rollingName
        self.background = background
        self.tint = tint
        self.onDone = onDone
        _order = State(initialValue: Array(names.indices))
    }

    private var isChanged: Bool { order != Array(names.indices) }

    private var note: String {
        var text = "Los puntos se mueven con cada jugador."
        if let rollingName { text += " Sigue tirando \(rollingName)." }
        return text
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Sortear", systemImage: "shuffle", action: shuffle)
                        .frame(minHeight: 44)
                }

                Section {
                    ForEach(order, id: \.self) { position in
                        let row = order.firstIndex(of: position) ?? 0
                        Text(names[position])
                            .frame(minHeight: 44, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue("Lugar \(row + 1) de \(order.count)")
                            .accessibilityActions {
                                if row > 0 { Button("Subir") { move(from: row, to: row - 1) } }
                                if row < order.count - 1 { Button("Bajar") { move(from: row, to: row + 1) } }
                            }
                    }
                    .onMove { source, destination in
                        order.move(fromOffsets: source, toOffset: destination)
                    }
                } footer: {
                    Text(note)
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(background)
            .navigationTitle("Cambiar el orden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") {
                        if isChanged { onDone(order) }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(tint)
        .presentationDetents([.medium, .large])
        .presentationBackground(background)
    }

    private func move(from: Int, to: Int) {
        order.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
    }

    /// A random order, always different from the one shown.
    private func shuffle() {
        guard order.count > 1 else { return }
        var shuffled = order.shuffled()
        while shuffled == order { shuffled = order.shuffled() }
        withAnimation { order = shuffled }
    }
}

#Preview {
    ReorderPlayersSheet(
        names: ["Ana", "Beto", "Caro", "Fer"], rollingName: "Fer",
        background: GeneralaWorld.feltDark, tint: GeneralaWorld.brass, onDone: { _ in }
    )
}
