import SwiftData
import SwiftUI

/// Debug-only launch arguments used to capture the App Store screenshots. The data and the
/// launch behavior are compiled out of Release builds; there the hooks below do nothing.
///
/// - `-seedDemoData`: opens an in-memory store with demo Players and Matches.
/// - `-demoScreen <name>`: with the demo data, opens a screen on launch. Names: `home`,
///   `truco`, `generala`, `burako` (the calculator, restored from a draft), `result`
///   (a finished Truco), `history`, `players`, `new-truco`, `new-generala`, `new-burako` (the New Match screens).
#if DEBUG
enum DemoData {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-seedDemoData") }

    static var screen: String? { isRequested ? UserDefaults.standard.string(forKey: "demoScreen") : nil }

    @MainActor
    static func container() throws -> ModelContainer {
        let container = try Store.container(inMemory: true)
        try seed(container.mainContext)
        return container
    }

    // MARK: - Data

    private static func seed(_ context: ModelContext) throws {
        let names = ["Marcos", "Lucía", "Nico", "Sofi", "Fede", "Caro", "Mati", "Juli"]
        let players = names.enumerated().map { index, name in
            Player(name: name, createdAt: .now.addingTimeInterval(-Double(index) * 86_400))
        }
        players.forEach(context.insert)
        let ago = { (minutes: Double) in Date.now.addingTimeInterval(-minutes * 60) }
        let couples = [
            ParticipantDraft(teamName: "Nosotros", players: [players[0], players[1]]),
            ParticipantDraft(teamName: "Ellos", players: [players[2], players[3]]),
        ]

        // Finished Truco (the result screen and the History).
        let finished = try Match.create(Truco.self, variant: .to30, participants: couples, in: context, date: ago(2_000))
        try finished.modify(Truco.self, date: ago(1_900)) { log in
            for (team, points) in [(0, 8), (1, 6), (0, 9), (1, 12), (0, 10), (1, 8), (0, 3)] {
                for _ in 0..<points { log.add(Truco.Entry(team: team, points: 1)) }
            }
        }

        // In progress, oldest first so the last one scored is on top.
        try generala(players: [players[0], players[1], players[4], players[5]], in: context, at: ago(90))
        try burako(players: [players[2], players[3], players[6], players[7]], in: context, at: ago(40))
        let truco = try Match.create(Truco.self, variant: .to30, participants: couples, in: context, date: ago(25))
        try truco.modify(Truco.self, date: ago(2)) { log in
            for (team, points) in [(0, 4), (1, 7), (0, 6), (1, 5), (0, 5), (1, 3), (0, 3), (1, 2)] {
                for _ in 0..<points { log.add(Truco.Entry(team: team, points: 1)) }
            }
        }
    }

    private static func generala(players: [Player], in context: ModelContext, at date: Date) throws {
        let match = try Match.create(
            Generala.self, variant: .standard,
            participants: players.map { .player($0) },
            in: context, date: date
        )
        // One category per round, every Player in turn. nil is a scratched cell.
        let rounds: [(Generala.Category, [Int?])] = [
            (.ones, [3, 2, 4, 1]),
            (.twos, [6, 8, 4, 6]),
            (.threes, [9, 6, 12, 9]),
            (.fours, [12, 8, 16, nil]),
            (.fives, [15, 20, 10, 15]),
            (.straight, [20, 25, nil, 20]),
            (.fullHouse, [30, 35, 30, 30]),
            (.sixes, [18, 24, 12, 18]),
        ]
        try match.modify(Generala.self, date: date.addingTimeInterval(60 * 60)) { log in
            for (category, values) in rounds {
                for (participant, value) in values.enumerated() {
                    let served = (category == .straight && value == 25) || (category == .fullHouse && value == 35)
                    log.add(Generala.Entry(
                        participant: participant,
                        category: category,
                        mark: value.map(Generala.Mark.points) ?? .scratched,
                        served: served
                    ))
                }
            }
        }
    }

    private static func burako(players: [Player], in context: ModelContext, at date: Date) throws {
        let match = try Match.create(
            Burako.self, variant: Burako.standardVariant,
            participants: [
                ParticipantDraft(teamName: "Nosotros", players: [players[0], players[1]]),
                ParticipantDraft(teamName: "Ellos", players: [players[2], players[3]]),
            ],
            in: context, date: date
        )
        let hands: [[Burako.Line]] = [
            [Burako.Line(cleanCanastas: 1, dirtyCanastas: 1, tilesMelded: 95, tilesInHand: 20, tookMuerto: true),
             Burako.Line(dirtyCanastas: 1, tilesMelded: 60, tilesInHand: 35, tookMuerto: true)],
            [Burako.Line(cleanCanastas: 1, tilesMelded: 120, tilesInHand: 0, wentOut: true, tookMuerto: true),
             Burako.Line(dirtyCanastas: 2, tilesMelded: 85, tilesInHand: 40, tookMuerto: true)],
            [Burako.Line(dirtyCanastas: 1, tilesMelded: 70, tilesInHand: 25, tookMuerto: true),
             Burako.Line(cleanCanastas: 2, tilesMelded: 110, tilesInHand: 10, wentOut: true, tookMuerto: true)],
        ]
        try match.modify(Burako.self, date: date.addingTimeInterval(30 * 60)) { log in
            for lines in hands {
                var hand = Burako.Hand(participantCount: 2)
                hand.lines = lines
                log.add(hand)
            }
        }
        // The Hand being entered: restored as the open calculator.
        var draft = Burako.Hand(participantCount: 2)
        draft.lines[0] = Burako.Line(cleanCanastas: 1, dirtyCanastas: 1, tilesMelded: 140, tilesInHand: 0, tookMuerto: true)
        try match.saveDraft(Burako.Draft(hand: draft, participant: 0))
    }

    // MARK: - Opening a screen

    fileprivate static func start(_ screen: String, in context: ModelContext) -> MatchFlowStart? {
        let all = (try? context.fetch(FetchDescriptor<Match>())) ?? []
        func open(_ kind: GameKind, _ status: MatchStatus) -> MatchFlowStart? {
            all.first { $0.kind == kind && $0.status == status }.map(MatchFlowStart.open)
        }
        switch screen {
        case "truco": return open(.truco, .inProgress)
        case "generala": return open(.generala, .inProgress)
        case "burako": return open(.burako, .inProgress)
        case "result": return open(.truco, .finished)
        case "new-truco": return .newMatch(.truco)
        case "new-generala": return .newMatch(.generala)
        case "new-burako": return .newMatch(.burako)
        default: return nil
        }
    }
}

extension View {
    /// Opens the screen named by `-demoScreen` over Home.
    func demoLaunchScreen(_ flow: Binding<MatchFlowStart?>, context: ModelContext) -> some View {
        onAppear {
            guard let screen = DemoData.screen, flow.wrappedValue == nil else { return }
            flow.wrappedValue = DemoData.start(screen, in: context)
        }
    }

    /// Selects the tab named by `-demoScreen`.
    func demoLaunchTab<Tab: Hashable>(_ selection: Binding<Tab>, history: Tab, players: Tab) -> some View {
        onAppear {
            switch DemoData.screen {
            case "history": selection.wrappedValue = history
            case "players": selection.wrappedValue = players
            default: break
            }
        }
    }
}
#else
extension View {
    func demoLaunchScreen(_ flow: Binding<MatchFlowStart?>, context: ModelContext) -> some View { self }

    func demoLaunchTab<Tab: Hashable>(_ selection: Binding<Tab>, history: Tab, players: Tab) -> some View { self }
}
#endif
