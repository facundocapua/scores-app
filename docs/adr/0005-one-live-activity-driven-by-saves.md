# One Live Activity, driven by saves, only inside a Match screen

The score of a Match In progress shows on the Lock Screen and in the Dynamic Island (SPEC §5.3.1). The app stays offline, so the activity is started and updated locally, with no push.

## Decision

- **One activity, only while a Match screen is on screen.** Several Matches can be In progress at once, but only one is being played. An activity per Match would fill the Lock Screen with abandoned Matches, and the island shows only two at a time. An earlier version kept the activity after "Inicio" because the Match was still In progress; on a real iPhone that felt invasive (an activity on the Lock Screen while on Home). Now leaving the Match screen (Home, another tab, closing the cover, the New Match screen) ends it, as do finishing and discarding. Locking the phone or backgrounding the app while the screen is showing keeps it, because that is when it is useful.
- **A single hook.** `MatchFlowView` tells `LiveActivityCoordinator` which Match is on screen, or none (one modifier: appear, disappear, Match change and scene phase). From then on the coordinator listens to `ModelContext.didSave` and rebuilds the content from the stored Match. Every change already ends in a save (points, Undo, Variant, rename, reorder, ending, discarding), so the three match views and `Match+Play` are not touched, and a Game added later gets its activity for free.
- **Pure mapping.** `MatchActivityState` turns a Match into the activity's content (rows, leaders, Turn, headline) with no ActivityKit, and is tested. The decision of start, update or end is `LiveActivityPolicy`, a pure function of (screen visible, scene phase, Match status, activity exists). A screen that disappears while the scene is not active is not treated as the user leaving (SwiftUI may tear views down in the background); it is reconciled when the app is active again.
- **No lingering activities.** Activities are marked stale 4 hours after their last update, in case iOS kills the app while it is in the background and nobody can end them. Any activity left from a previous run is ended on launch; the app always opens on Home, so none should exist then.
- **The extension bundles the three world fonts.** An extension cannot use the app's fonts. About 280 KB is a small price for keeping the scoreboard's numbers in the Game's face; if a font fails to load, SwiftUI falls back to the system font.

## Considered Options

- **An activity per Match in progress:** clutter and stale data, as above.
- **Calling the coordinator from every score action:** touches every match view and misses Undo and ending paths.
- **Push updates:** need a server; against the offline principle.
