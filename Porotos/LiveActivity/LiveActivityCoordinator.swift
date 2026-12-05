import ActivityKit
import SwiftData
import SwiftUI

/// Keeps one Live Activity in step with the Match being played (SPEC §5.3, ADR 0003).
///
/// The activity lives only while a Match screen is on screen (`LiveActivityPolicy`): leaving
/// it (Home, the New Match screen, closing the cover) ends it, while locking the phone does
/// not. There is a single hook into the screens: `MatchFlowView` calls `show` with the Match
/// on screen, or `nil`. After that, every change to the Match (a point, Undo, a Variant change, a rename,
/// ending, discarding) goes through a SwiftData save, and the coordinator listens to
/// `ModelContext.didSave` and refreshes from the stored Match. The match views don't know it
/// exists. Everything is local: no push, no network.
@MainActor
final class LiveActivityCoordinator {
    static let shared = LiveActivityCoordinator()

    private var matchID: UUID?
    private var context: ModelContext?
    /// The running activity's id. ActivityKit's `Activity` isn't Sendable, so it is looked up
    /// by id wherever it is awaited.
    private var activityID: String?
    private var observer: NSObjectProtocol?
    private var screenVisible = false
    private var phase: ScenePhase = .active

    private var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// The Match on screen now, or `nil` when no Match screen is showing. One activity at a
    /// time. Leaving the Match ends the activity even if it is still In progress; a phone
    /// that goes to the lock screen with the Match still showing keeps it.
    func show(_ match: Match?) {
        if let match {
            if match.id != matchID { retire() }
            matchID = match.id
            context = match.modelContext
            screenVisible = true
            observe()
        } else {
            screenVisible = false
        }
        refresh()
    }

    /// The app moved to the foreground or background. Reconciles a screen that went away
    /// while it was not active.
    func scenePhaseChanged(_ phase: ScenePhase) {
        self.phase = phase
        refresh()
    }

    /// At launch: whatever was left from a previous run (killed app, old Match) is stale.
    func endStale() async {
        for activity in Activity<MatchActivityAttributes>.activities where activity.id != activityID {
            await Self.end(activity.id)
        }
    }

    // MARK: - Private

    private func observe() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in LiveActivityCoordinator.shared.refresh() }
        }
    }

    private func refresh() {
        guard let matchID, let context else { return }
        let match = try? context.fetch(FetchDescriptor<Match>(predicate: #Predicate { $0.id == matchID })).first
        switch LiveActivityPolicy.action(
            screenVisible: screenVisible, phase: phase, status: match?.status, hasActivity: activityID != nil
        ) {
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
            content: ActivityContent(state: state, staleDate: Self.staleDate()),
            pushType: nil
        ))?.id
    }

    private func retire() {
        guard let id = activityID else { return }
        activityID = nil
        Task { await Self.end(id) }
    }

    private nonisolated static func staleDate() -> Date {
        Date().addingTimeInterval(LiveActivityPolicy.staleInterval)
    }

    private nonisolated static func update(_ id: String, _ state: MatchActivityState.State) async {
        let activity = Activity<MatchActivityAttributes>.activities.first { $0.id == id }
        await activity?.update(ActivityContent(state: state, staleDate: Self.staleDate()))
    }

    private nonisolated static func end(_ id: String) async {
        let activity = Activity<MatchActivityAttributes>.activities.first { $0.id == id }
        await activity?.end(nil, dismissalPolicy: .immediate)
    }
}

extension View {
    /// Shows `match` in the Live Activity while this screen is open, and only then. Pass
    /// `nil` for screens that are not a Match (the New Match screen).
    func tracksLiveActivity(of match: Match?) -> some View {
        modifier(TracksLiveActivity(match: match))
    }
}

private struct TracksLiveActivity: ViewModifier {
    var match: Match?
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear {
                LiveActivityCoordinator.shared.scenePhaseChanged(scenePhase)
                LiveActivityCoordinator.shared.show(match)
            }
            .onChange(of: match?.id) { LiveActivityCoordinator.shared.show(match) }
            .onChange(of: scenePhase) { LiveActivityCoordinator.shared.scenePhaseChanged(scenePhase) }
            .onDisappear { LiveActivityCoordinator.shared.show(nil) }
    }
}
