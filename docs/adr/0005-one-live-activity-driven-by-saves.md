# One Live Activity, driven by saves

The score of a Match In progress shows on the Lock Screen and in the Dynamic Island (SPEC §5.3.1). The app stays offline, so the activity is started and updated locally, with no push.

## Decision

- **One activity, for the Match on screen.** Several Matches can be In progress at once, but only one is being played. An activity per Match would fill the Lock Screen with abandoned Matches (a Match left In progress for a week is still In progress), the island shows only two at a time, and iOS ends activities after 8 hours anyway. Opening or creating another Match replaces the activity.
- **A single hook.** `MatchFlowView` tells `LiveActivityCoordinator` which Match is on screen (one modifier). From then on the coordinator listens to `ModelContext.didSave` and rebuilds the content from the stored Match. Every change already ends in a save (points, Undo, Variant, rename, reorder, ending, discarding), so the three match views and `Match+Play` are not touched, and a Game added later gets its activity for free.
- **Pure mapping.** `MatchActivityState` turns a Match into the activity's content (rows, leaders, Turn, headline) with no ActivityKit, and is tested. The decision of start, update or end is a pure function of the Match's status and whether an activity exists.
- **Stale activities end on launch.** An activity from a killed run is not in step with any screen; it comes back when the Match is opened again.
- **The extension bundles the three world fonts.** An extension cannot use the app's fonts. About 280 KB is a small price for keeping the scoreboard's numbers in the Game's face; if a font fails to load, SwiftUI falls back to the system font.

## Considered Options

- **An activity per Match in progress:** clutter and stale data, as above.
- **Calling the coordinator from every score action:** touches every match view and misses Undo and ending paths.
- **Push updates:** need a server; against the offline principle.
