import SwiftData
import SwiftUI

/// The New Match screen for Burako (SPEC §5.2): "Individual" or "Parejas", the Players (seated
/// from the inline roster, ordered or drawn in individual, swapped by dragging in Pairs), the automatic Team names, the
/// Target score and the Muerto, with "Empezar" fixed at the bottom. It preloads the setup it is
/// given (the remembered one, or a Rematch's).
struct BurakoNewMatchView: View {
    var onStart: (Match) -> Void
    var onCancel: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isPairs: Bool
    /// The Players: a list in individual, or two pairs (1 and 2 against 3 and 4).
    @State private var lineup: Lineup<Player>
    /// A Team name edited by hand. `nil` means the automatic one.
    @State private var customNames: [String?]
    /// A preset Target score, or `Self.otherTarget`.
    @State private var targetChoice: Int
    @State private var otherTarget: String
    @State private var muerto: Burako.Muerto
    @State private var showingRules = false
    @FocusState private var otherFocused: Bool

    private static let otherTarget = 0
    private static let pairSize = 2

    init(setup: MatchSetup<Burako.Variant>, onStart: @escaping (Match) -> Void, onCancel: @escaping () -> Void) {
        self.onStart = onStart
        self.onCancel = onCancel

        let pairs = Burako.isPairs(setup.participants)
        var custom: [String?] = [nil, nil]
        let lineup: Lineup<Player>
        if pairs {
            let blocks = (0..<2).map { pair in
                setup.participants.indices.contains(pair) ? setup.participants[pair].players.compactMap { $0 } : []
            }
            lineup = Lineup(blocks: blocks, capacity: Self.pairSize)
            for pair in 0..<2 where setup.participants.indices.contains(pair) {
                let automatic = Burako.defaultTeamName(at: pair, players: lineup.blocks[pair].map(\.name))
                if let name = setup.participants[pair].teamName, !name.isEmpty, name != automatic { custom[pair] = name }
            }
        } else {
            lineup = .list(setup.participants.flatMap(\.players).compactMap { $0 }, capacity: Burako.maxPlayers)
        }
        _isPairs = State(initialValue: pairs)
        _lineup = State(initialValue: lineup)
        _customNames = State(initialValue: custom)

        let target = setup.variant.target
        _targetChoice = State(initialValue: Burako.Variant.presets.contains(target) ? target : Self.otherTarget)
        _otherTarget = State(initialValue: Burako.Variant.presets.contains(target) ? "" : String(target))
        _muerto = State(initialValue: setup.variant.muerto)
    }

    // MARK: - Derived

    private func automaticName(_ pair: Int) -> String {
        let names = lineup.blocks.indices.contains(pair) ? lineup.blocks[pair].map(\.name) : []
        return Burako.defaultTeamName(at: pair, players: names)
    }

    private func teamName(_ pair: Int) -> String {
        TeamName.resolved(customNames[pair] ?? "", default: automaticName(pair))
    }

    private var drafts: [ParticipantDraft] {
        if isPairs {
            return (0..<2).map { .team(teamName($0), players: lineup.blocks[$0]) }
        }
        return lineup.all.map { .player($0) }
    }

    private var target: Int? {
        let value = targetChoice == Self.otherTarget ? Int(otherTarget) : targetChoice
        guard let value, Burako.Variant.isValidTarget(value) else { return nil }
        return value
    }

    private var canStart: Bool {
        target != nil && Burako.canStart(with: drafts)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    modePicker
                }

                roster

                variantSection
            }
            .rosterReorderable()
            .navigationTitle("Burako")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar", action: onCancel)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reglas", systemImage: "book") { showingRules = true }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Listo") { otherFocused = false }
                }
            }
            .sheet(isPresented: $showingRules) { RulesSheet(kind: .burako, variant: nil) }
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
                .disabled(!canStart)
            }
        }
    }

    // MARK: - Mode

    private var modePicker: some View {
        Picker("Modo", selection: Binding(get: { isPairs }, set: setPairs)) {
            Text("Individual").tag(false)
            Text("Parejas").tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityLabel("Modo")
    }

    /// Switching modes keeps the chosen Players: the pairs are formed as 1 and 2 against 3
    /// and 4 (SPEC §5.2).
    private func setPairs(_ pairs: Bool) {
        guard pairs != isPairs else { return }
        lineup = pairs ? lineup.asPairs(capacity: Self.pairSize) : lineup.asList(capacity: Burako.maxPlayers)
        customNames = [nil, nil]
        isPairs = pairs
    }

    // MARK: - Players

    @ViewBuilder
    private var roster: some View {
        if isPairs {
            PlayerRoster(
                lineup: $lineup,
                kind: .burako,
                blockTitles: (0..<2).map { "Pareja \($0 + 1)" },
                blockHeader: { pair in
                    AnyView(
                        TextField(automaticName(pair), text: nameBinding(pair))
                            .submitLabel(.done)
                            .accessibilityLabel("Nombre de la pareja \(pair + 1)")
                    )
                }
            )
            .onChange(of: lineup) { old, new in
                // A pair that changes goes back to its automatic name (SPEC §3.3).
                for pair in 0..<2 where old.blocks[pair] != new.blocks[pair] { customNames[pair] = nil }
            }
        } else {
            PlayerRoster(lineup: $lineup, kind: .burako)
        }
    }

    private func nameBinding(_ pair: Int) -> Binding<String> {
        Binding(
            get: { customNames[pair] ?? automaticName(pair) },
            set: { text in
                let limited = TeamName.limited(text)
                let cleaned = limited.trimmingCharacters(in: .whitespacesAndNewlines)
                customNames[pair] = (cleaned.isEmpty || limited == automaticName(pair)) ? nil : limited
            }
        )
    }

    // MARK: - Variant

    /// Segmented, or a menu at accessibility sizes, where the segments don't fit.
    @ViewBuilder
    private var targetPicker: some View {
        let picker = Picker("Meta", selection: $targetChoice) {
            ForEach(Burako.Variant.presets, id: \.self) { preset in
                Text(String(preset)).tag(preset)
            }
            Text("Otra").tag(Self.otherTarget)
        }
        if dynamicTypeSize.isAccessibilitySize {
            picker.pickerStyle(.menu)
        } else {
            picker.pickerStyle(.segmented)
        }
    }

    private var variantSection: some View {
        Section("Variante") {
            targetPicker

            if targetChoice == Self.otherTarget {
                HStack {
                    Text("Otra")
                    TextField("3000", text: $otherTarget)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .focused($otherFocused)
                        .onChange(of: otherTarget) { _, text in
                            let digits = String(text.filter(\.isNumber).prefix(5))
                            if digits != text { otherTarget = digits }
                        }
                        .accessibilityLabel("Meta")
                }
                .frame(minHeight: 44)
            }

            Picker("Muerto", selection: $muerto) {
                ForEach(Burako.Muerto.allCases, id: \.self) { option in
                    Text(option.displayName).tag(option)
                }
            }
            .pickerStyle(.menu)
        }
    }

    // MARK: - Start

    private func start() {
        guard let target else { return }
        do {
            let match = try Match.create(
                Burako.self,
                variant: Burako.Variant(target: target, muerto: muerto),
                participants: drafts,
                in: context
            )
            onStart(match)
        } catch {
            assertionFailure("Could not create the Match: \(error)")
        }
    }
}

#Preview("First time") {
    BurakoNewMatchView(
        setup: MatchSetup(variant: Burako.standardVariant, participants: Burako.initialParticipants),
        onStart: { _ in },
        onCancel: {}
    )
    .modelContainer(try! Store.container(inMemory: true))
}
