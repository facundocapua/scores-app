import SwiftData
import SwiftUI

/// Home, the Jugar tab (SPEC §5.1): the Matches In progress (the last one scored first, up to
/// 3 plus "Ver todas") and the Game cards below.
struct HomeView: View {
    static let visibleMatches = 3

    @Environment(\.modelContext) private var context
    @Query(
        filter: #Predicate<Match> { $0.statusRaw == "inProgress" },
        sort: \Match.lastEntryAt,
        order: .reverse
    )
    private var inProgress: [Match]
    @State private var flow: MatchFlowStart?
    @State private var showingAbout = false

    var body: some View {
        NavigationStack {
            List {
                if !inProgress.isEmpty {
                    Section {
                        InProgressRows(matches: Array(inProgress.prefix(Self.visibleMatches))) { flow = .open($0) }
                        if inProgress.count > Self.visibleMatches {
                            NavigationLink("Ver todas") {
                                InProgressList { flow = .open($0) }
                            }
                        }
                    }
                }

                Section("Nueva partida") {
                    ForEach(GameKind.allCases, id: \.self) { kind in
                        GameCard(kind: kind) { flow = .newMatch(kind) }
                            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Porotos")
                        .font(DisplayFont.shrikhand.scaled(28, relativeTo: .title))
                        .foregroundStyle(Color.brand)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Acerca de Porotos", systemImage: "info.circle") { showingAbout = true }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .sheet(isPresented: $showingAbout) { AboutView() }
        .matchFlowCover($flow)
        .demoLaunchScreen($flow, context: context)
    }
}

/// The rows of the Matches In progress, with swipe to delete and confirmation (the same as
/// Discard, SPEC §6.3).
struct InProgressRows: View {
    var matches: [Match]
    var onOpen: (Match) -> Void
    @State private var discarding: Match?

    var body: some View {
        // A Match of an unknown Game (saved by a newer version) stays in the store, hidden.
        ForEach(matches.filter { $0.kind != nil }) { match in
            InProgressRow(match: match) { onOpen(match) }
                .swipeActions {
                    Button("Descartar partida", systemImage: "trash", role: .destructive) { discarding = match }
                }
        }
        .confirmationDialog(
            "¿Descartar la partida?",
            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
            titleVisibility: .visible,
            presenting: discarding
        ) { match in
            Button("Descartar partida", role: .destructive) { match.attempt { try match.delete() } }
        }
    }
}

/// "Ver todas": every Match In progress.
struct InProgressList: View {
    var onOpen: (Match) -> Void
    @Query(
        filter: #Predicate<Match> { $0.statusRaw == "inProgress" },
        sort: \Match.lastEntryAt,
        order: .reverse
    )
    private var inProgress: [Match]

    var body: some View {
        List {
            InProgressRows(matches: inProgress, onOpen: onOpen)
        }
        .navigationTitle("Partidas en curso")
    }
}

/// What an In progress row says about a Match. With one or two Participants, every score.
/// With more, only who leads and, in Generala, whose Turn it is: 6 Players with 20-letter
/// names would otherwise make the row nine lines tall. VoiceOver still hears every score.
struct InProgressSummary: Equatable {
    /// The headline: the scores of 1 or 2 Participants, or the state of a larger Match
    /// ("Lidera Ana · 120", "Empatan Ana y Beto · 30", "Empate en 30", "Recién empieza").
    var headline: String
    /// "Tira Fer", when the Game has Turns and someone is still to roll.
    var turn: String?
    /// Everybody's score, "Ana 30 · Beto 20 · ...". Not shown when there are more than two
    /// Participants; the row's VoiceOver label includes it.
    var allScores: String?

    init(match: Match) {
        let names = match.orderedParticipants.map(\.name)
        guard let kind = match.kind, let rules = GameCatalog.rules(for: kind),
              let outcome = try? match.outcome(using: rules)
        else {
            headline = names.joined(separator: " · ")
            return
        }
        allScores = zip(names, outcome.scores).map { "\($0) \($1)" }.joined(separator: " · ")
        if names.count <= 2 {
            headline = allScores ?? ""
        } else {
            headline = Self.headline(names: names, scores: outcome.scores)
        }
        if kind == .generala,
           let log = try? match.log(Generala.self),
           let index = Generala.turn(participantCount: names.count, entries: log.entries),
           names.indices.contains(index) {
            turn = "Tira \(names[index])"
        }
    }

    /// The headline of a Match with more than two Participants.
    static func headline(names: [String], scores: [Int]) -> String {
        let top = scores.max() ?? 0
        let leaders = Outcome.leaders(scores)
        guard scores.contains(where: { $0 != 0 }) else { return "Recién empieza" }
        switch leaders.count {
        case 1:
            return "Lidera \(names[leaders[0]]) · \(top)"
        case names.count:
            return "Empate en \(top)"
        case 2:
            return "Empatan \(names[leaders[0]]) y \(names[leaders[1]]) · \(top)"
        default:
            return "Empatan \(leaders.count) jugadores · \(top)"
        }
    }

    /// What VoiceOver reads for the row, with every score even when they are not shown.
    func spokenLabel(game: String) -> String {
        [game, headline, turn, headline == allScores ? nil : allScores]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// A Match In progress: its Game's art, the summary and "Seguir".
struct InProgressRow: View {
    var match: Match
    var onContinue: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let summary = InProgressSummary(match: match)
        let kind = match.kind ?? .truco  // rows are only built for known Games (see InProgressRows)
        // At accessibility sizes the button goes below the text, so neither is squeezed.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            // At accessibility sizes the thumbnail goes above the text, which then gets the
            // full width (long names would otherwise break in the middle of a word).
            let head = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            head {
                GameThumbnail(kind: kind)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.displayName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(summary.headline)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    if let turn = summary.turn {
                        Text(turn)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.brand)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: onContinue) {
                Text("Seguir")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.onBrand)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, minHeight: 44)
                    .background(Color.brandFill, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onContinue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.spokenLabel(game: kind.displayName))
        .accessibilityAction(named: "Seguir", onContinue)
        .accessibilityAddTraits(.isButton)
    }
}

/// A Game card that previews its world (`DESIGN.md`, Shell). The Games still to be built are
/// shown disabled.
struct GameCard: View {
    var kind: GameKind
    var action: () -> Void

    private var isAvailable: Bool { GameCatalog.rules(for: kind) != nil }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    GameTitle(kind: kind)
                    Text(tagline)
                        .font(.footnote)
                        // On the lightest felt, 85% ink falls to 4.3:1, so Generala keeps full ink.
                        .opacity(kind == .generala ? 1 : 0.85)
                }
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                GameArt(kind: kind, size: 70)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 112)
            .background { GameWorldBackground(kind: kind) }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : 0.5)
    }

    private var tagline: String {
        switch kind {
        case .truco: "A 15 o a 30, con fósforos"
        case .generala: "De 2 a 6 jugadores, con planilla"
        case .burako: "En parejas o de a uno"
        }
    }

    /// The same ink for the three titles: each world's text color.
    private var ink: Color {
        switch kind {
        case .truco: TrucoWorld.ink
        case .generala: GeneralaWorld.ink
        case .burako: BurakoWorld.ink
        }
    }
}

#Preview {
    let container = try! Store.container(inMemory: true)
    let match = try! Match.create(Truco.self, variant: .to30, participants: Truco.initialParticipants, in: container.mainContext)
    try! match.modify(Truco.self) { $0.add(.init(team: 0, points: 1)) }
    return HomeView().modelContainer(container)
}

#Preview("In progress, 6 long names") {
    let container = try! Store.container(inMemory: true)
    let context = container.mainContext
    let names = ["Maximiliano Gonzalez", "Ana Paula Rodriguez", "Juan Bautista Perez", "Maria de los Angeles", "Facundo Capuaaaaaaaa", "Cristobal Colon Sosa"]
    let people = names.map { Player(name: $0) }
    people.forEach { context.insert($0) }
    let generala = try! Match.create(Generala.self, variant: .standard, participants: people.map { .player($0) }, in: context)
    try! generala.modify(Generala.self) { Generala.place(.points(30), in: .fullHouse, of: 0, log: &$0) }
    try! generala.modify(Generala.self) { Generala.place(.points(20), in: .fullHouse, of: 1, log: &$0) }
    let truco = try! Match.create(Truco.self, variant: .to30, participants: Truco.initialParticipants, in: context)
    try! truco.modify(Truco.self) { $0.add(.init(team: 0, points: 4)) }
    try! Match.create(Burako.self, variant: .init(target: 3000, muerto: .addsAndSubtracts), participants: [
        ParticipantDraft(teamName: "Nosotros"), ParticipantDraft(teamName: "Ellos"),
    ], in: context)
    return HomeView().modelContainer(container)
}
