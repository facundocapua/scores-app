import ActivityKit
import SwiftData
import SwiftUI

/// Keeps one Live Activity in step with the Match being played (SPEC §5.3, ADR 0003).
///
/// There is a single hook into the screens: `MatchFlowView` calls `track` when a Match is
/// shown. After that, every change to the Match (a point, Undo, a Variant change, a rename,
/// ending, discarding) goes through a SwiftData save, and the coordinator listens to
/// `ModelContext.didSave` and refreshes from the stored Match. The match views don't know it
/// exists. Everything is local: no push, no network.
@MainActor
final class LiveActivityCoordinator {
    static let shared = LiveActivityCoordinator()

    /// What to do with the activity after a change to the Match.
    enum Action: Equatable {
        case start, update, end, nothing
    }

    /// The decision, apart from ActivityKit so it can be tested: a Match In progress keeps (or
    /// gets back, after an Undo that reopens it) an activity; anything else ends it.
    nonisolated static func action(status: MatchStatus?, hasActivity: Bool) -> Action {
        switch (status, hasActivity) {
        case (.inProgress?, true): .update
        case (.inProgress?, false): .start
        case (_, true): .end
        case (_, false): .nothing
        }
    }

    private var matchID: UUID?
    private var context: ModelContext?
    /// The running activity's id. ActivityKit's `Activity` isn't Sendable, so it is looked up
    /// by id wherever it is awaited.
    private var activityID: String?
    private var observer: NSObjectProtocol?

    private var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// The Match on screen now. One activity at a time: the Match you are playing replaces
    /// the previous one. Leaving the screen does not end it, because the Match is still in
    /// progress and the phone is probably on the table.
    func track(_ match: Match?) {
        guard let match, match.id != matchID else { return }
        retire()
        matchID = match.id
        context = match.modelContext
        if observer == nil {
            observer = NotificationCenter.default.addObserver(
                forName: ModelContext.didSave, object: nil, queue: .main
            ) { _ in
                Task { @MainActor in LiveActivityCoordinator.shared.refresh() }
            }
        }
        refresh()
    }

    /// At launch: whatever was left from a previous run (killed app, old Match) is stale.
    func endStale() async {
        for id in Activity<MatchActivityAttributes>.activities.map(\.id) {
            await Self.end(id)
        }
    }

    // MARK: - Private

    private func refresh() {
        guard let matchID, let context else { return }
        let match = try? context.fetch(FetchDescriptor<Match>(predicate: #Predicate { $0.id == matchID })).first
        switch Self.action(status: match?.status, hasActivity: activityID != nil) {
        case .start:
            if let match, let state = MatchActivityState.make(match) { start(match, state) }
        case .update:
            if let match, let state = MatchActivityState.make(match), let id = activityID {
                Task { await Self.update(id, state) }
            }
        case .end:
            retire()
        case .nothing:
            break
        }
        // A discarded Match is gone for good; a finished one can still come back with Undo.
        if match == nil {
            self.matchID = nil
            self.context = nil
        }
    }

    private func start(_ match: Match, _ state: MatchActivityState.State) {
        guard isEnabled, let kind = match.kind else { return }
        let attributes = MatchActivityAttributes(kind: kind.rawValue, matchID: match.id.uuidString)
        activityID = (try? Activity.request(
            attributes: attributes,
            content: ActivityContent(state: state, staleDate: nil),
            pushType: nil
        ))?.id
    }

    private func retire() {
        guard let id = activityID else { return }
        activityID = nil
        Task { await Self.end(id) }
    }

    private nonisolated static func update(_ id: String, _ state: MatchActivityState.State) async {
        let activity = Activity<MatchActivityAttributes>.activities.first { $0.id == id }
        await activity?.update(ActivityContent(state: state, staleDate: nil))
    }

    private nonisolated static func end(_ id: String) async {
        let activity = Activity<MatchActivityAttributes>.activities.first { $0.id == id }
        await activity?.end(nil, dismissalPolicy: .immediate)
    }
}

extension View {
    /// Shows `match` in the Live Activity while its screens are open.
    func tracksLiveActivity(of match: Match?) -> some View {
        self
            .onAppear { LiveActivityCoordinator.shared.track(match) }
            .onChange(of: match?.id) { LiveActivityCoordinator.shared.track(match) }
    }
}
