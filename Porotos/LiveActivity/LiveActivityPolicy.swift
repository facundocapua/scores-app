import SwiftUI

/// When the Live Activity exists (SPEC §5.3.1, ADR 0005): only while a Match screen is on
/// screen. A pure function, apart from ActivityKit so it can be tested.
enum LiveActivityPolicy {
    /// What to do with the activity.
    enum Action: Equatable {
        case start, update, end, nothing
    }

    /// How long an activity may go without an update before the system marks it stale. If iOS
    /// kills the app in the background, nobody ends the activity; this bounds how long it
    /// keeps looking current (it is also ended at the next launch).
    static let staleInterval: TimeInterval = 4 * 60 * 60

    /// - Parameters:
    ///   - screenVisible: a Match screen is showing the Match (not Home, not the New Match
    ///     screen, not another tab, not a closed cover).
    ///   - phase: the scene phase. Locking the phone or switching apps moves it away from
    ///     `.active` while the screen is still "visible", and that must keep the activity.
    ///   - status: the stored Match's status, `nil` if it was discarded.
    ///   - hasActivity: an activity is running.
    static func action(
        screenVisible: Bool,
        phase: ScenePhase,
        status: MatchStatus?,
        hasActivity: Bool
    ) -> Action {
        guard screenVisible else {
            // The screen is gone. Out of the foreground that may be the system tearing the
            // view tree down, not the user leaving, so it waits until the app is active again.
            guard phase == .active else { return .nothing }
            return hasActivity ? .end : .nothing
        }
        switch (status, hasActivity) {
        case (.inProgress?, true): return .update
        case (.inProgress?, false): return .start
        case (_, true): return .end
        case (_, false): return .nothing
        }
    }
}
