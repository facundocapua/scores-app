# Design

Visual identity of **Porotos**. Decided in the ticket [Visual identity with impeccable](https://github.com/facundocapua/scores-app/issues/3). The reference prototype is on the branch `prototype/identidad-visual` (`prototypes/identidad-visual/index.html`).

## Principle

**A common shell and one world per Game.** The app (Home, History, Players and "Acerca de Porotos", i.e. About Porotos) is native iOS with the brand color. On entering a Match, the scoring screen adopts the Game's own world. The world provides background, palette, display typography and a distinctive gesture. Navigation and controls are always the native iOS ones (navigation bar, sheets, steppers, switches and segmented control).

Adding a new Game means defining its world with these same four elements.

## Shell (Porotos)

- **Brand:** bean red `#8E2A23` as tint, with `#FFF6EE` text on top of it (7.9:1). In dark mode the tint used for text and icons lightens to `#E5857A`, because `#8E2A23` reaches only 2:1 over the dark system backgrounds. As a fill carrying `#FFF6EE` text, the red stays `#8E2A23` in both modes.
- **Background and surfaces:** system semantic colors (`systemGroupedBackground` and `secondarySystemGroupedBackground`). Automatic light and dark mode.
- **Wordmark:** "Porotos" in **Shrikhand**, only in the Home title. Everything else uses SF Pro with Dynamic Type.
- **Home = game picker:** at the top, one row per In progress Match with the "Seguir" (Continue) button (up to 3, plus "Ver todas", See all); below, "Nueva partida" (New match) with one full-width card per Game that previews its world. The full flow is in `docs/SPEC.md`.
- **Game cards:** each has the same decorative art on the right, 70 pt, hidden from VoiceOver: five matchsticks (Truco), three ivory dice with dark pips thrown on the felt, a little rotated (Generala), and four ivory tiles fanned out with numbers in the four tile colors (Burako). The title and the tagline are centered vertically as a block.
- **Titles:** the three Game titles use the world's text color (Generala no longer uses brass) and one cap height (22 pt at the default size, scaling with Dynamic Type). Each display face (Bevan, Abril Fatface, Alfa Slab One) is sized from its own cap-height metric, and the title's box is trimmed to the cap height, so they sit at the same optical height and the same distance from the tagline whatever each face's ascent and descent.
- **In progress row:** a 56 pt thumbnail with the Game's world color and art on the left, the summary in the middle and "Seguir" (bean red, `#FFF6EE` on it) on the right. The summary leads with what matters: with 1 or 2 Participants, all the scores; with more, only the state of the lead ("Lidera Ana · 120", "Empatan Ana y Beto · 30", "Empate en 30", or "Recién empieza" while everybody is at 0), never the full list, so the row stays short with 6 long names. Generala adds "Tira Fer" (Fer rolls) in the brand tint. VoiceOver still reads every score. At accessibility sizes the thumbnail goes above the text and "Seguir" below it, so long names (up to 20 characters, 6 Players) keep the full width and never break in the middle of a word or truncate.
- **Tab bar:** Jugar · Historial · Jugadores (Play · History · Players).

## Truco: matchsticks

- **Background:** night table, from `#221A15` to `#17120F`. Always dark.
- **Matchsticks:** stick `#E8CF9C` with border `#B99560` and head `#C23B22`. Each group of five forms a square (left, top, right, bottom) plus the diagonal.
- **Layout:** two columns (Nosotros | Ellos, i.e. Us | Them). Each shows the name, the number of points, the matchsticks of the malas, a dotted line and those of the buenas.
- **Hierarchy:** the Team that is ahead looks larger and in amber `#F2B33D`; the other one, smaller and muted `#A8998A`.
- **Display:** **Bevan** for names, numbers and the +1 button.
- **Interaction:** tapping the column or the +1 adds a point. The − is on the side. Undo goes in the navigation bar. "Terminar partida" (End match) is isolated at the bottom, in `#E8826F`.
- **End:** on reaching the maximum, the screen inverts (light background `#F3E9D8`, dark text) with "¡Ganaron …!" (They won!) and the Rematch button.

## Generala: casino felt

- **Background:** green felt with overhead light, from `#127049` to `#0D5A3B` and `#083D28`.
- **Accents:** brass `#D8B45A` for the Scoresheet frame, the totals and the Player who is rolling. Text `#F4F0E2`, secondary text `#D2E6DA` (the prototype's `#A9C7B5` gave 3.4:1 under the overhead light, `#127049`; this one gives 4.7:1). Brass is used only on large text and borders, never on small text.
- **Scoresheet:** categories go in rows (ones to sixes with die faces, Straight, Full house, Four of a kind, Generala, Double Generala and Total) and Players in columns. A line separates the numbers section from the combinations section.
- **Turn:** the column of the Player who is rolling is highlighted with a brass veil and the label "Tira" (Rolls).
- **Cells:** empty, with a faint dot; Served with a brass superscript "S"; Scratched as an "✕" in the text color `#F4F0E2` (it does not depend on color alone).
- **Display:** **Abril Fatface** for the title and the totals. On Home, the title uses the text color, like the other Games. The numbers in the cells use tabular SF Rounded.
- **Interaction:** tapping a cell opens a native sheet with the possible values, the served option and "Tachar" (Scratch). On scoring, the Turn passes to the next Player. "Terminar partida" is in the "⋯" menu.

## Burako: tiles on the table

- **Background:** petrol-green table, from `#123B40` to `#0C2C30`. Text `#EAF2F0`, secondary `#9DB9B6` and action `#F2C14E`.
- **Tiles:** ivory `#F7F2E6` with edge `#D9CFB8`. The numbers come in the four tile colors: red `#C62828`, blue `#1E5BB8`, black `#1F1F1F` and amber `#946409` (the prototype's yellow `#D9930D` darkened without changing the hue until it passes 4.5:1 on the ivory: it gives 4.6:1). Total scores are written with tiles, one digit per tile, alternating colors.
- **Display:** **Alfa Slab One** for tiles and titles.
- **Match screen (race):** one rack per Participant (Player or Team) with the total in tiles and a progress bar toward the Target score ("faltan N", N to go). Below, the Hands played as chips. Main button: "Anotar mano N" (Score hand N). "Terminar partida" is in the "⋯" menu.
- **Score hand (calculator):** a screen with each Participant's total in miniature and one form section per Participant, headed by their name. Each section has steppers for clean and dirty canastas, numeric fields for the Tiles melded and Tiles in hand, and switches for "Cerró" (Went out) and "Tomó el muerto" (Took the Muerto). It shows the result of the Hand in tiles and what the Participant's total would become. The values are in `docs/SPEC.md`.
- **Counting tiles with the camera:** each tile field has a 44 pt camera button. The camera screen is the same petrol-green world: the preview in a 3:4 frame with each tile outlined (a dark halo under a yellow stroke, so it reads over any photo), a quiet count ("12 fichas a la vista"), a torch button that gets a yellow halo in low light, and "Contar" as the yellow main button in Alfa Slab One. The review shows the frozen frame with the same outlines; doubtful tiles are outlined in the `end` coral with a dashed line and a "?" badge (not color alone) and are listed above the group rows as 44 pt buttons. The five group rows sit on the faint surface with a count in yellow and a stepper; the total is written with tiles and is replaced by "Resolvé las dudas" while a doubt is open. At accessibility sizes the rows stack and the two buttons scroll with the content instead of covering the screen. Markers and badges do not scale with Dynamic Type.

## Live Activity

The score of the Match being played on the Lock Screen and in the Dynamic Island, only while its screen is open (SPEC §5.3.1). It wears the Game's world, because the Lock Screen is where the table's identity is most missed.

- **Lock Screen:** the world's background as the activity tint, the title in the world's display face (17 pt, "Truco a 30"), and on the right, in Generala, "Tira Fer" in brass. One or two Participants: two columns with the name and a big number (36 pt, 44 pt for the leader). Three or four: rows with name and number (22 pt). Five or six: the lead's headline in the display face ("Lidera Ana · 120") and "y 5 más" below, so six long names never grow the card. Names are cut at 12 characters.
- **Leader:** accent number and bold name (Truco amber `#F2B33D`, Generala brass `#D8B45A`, Burako yellow `#F2C14E`); in lists also a star, so it never relies on color alone. The others use the world's secondary text.
- **Dynamic Island:** compact with two Participants shows both scores, one on each side of the camera (the leader in the accent); with more, the Game's symbol and the lead's score. Minimal is the Game's symbol in the accent. Expanded shows the same card as the Lock Screen. The island is always black, so only text and accent colors apply.
- **Typography:** the Bevan, Abril Fatface and Alfa Slab One faces are bundled in the extension as well (about 280 KB; the wordmark's Shrikhand is not), because an extension cannot read the app's fonts. Numbers are the display moment; names and labels use SF. Everything scales with Dynamic Type.
- **Contrast:** the same pairs as the worlds (ink and secondary text over the background, accent only on large numbers).

## Icon

**Handful of beans:** four loose beans (two red `#8E2A23`, one black `#2B211C` and one golden `#C9A15A`) on a light background `#F6EBDD`.

## Common rules

- Touch targets of at least 44 pt. The +1 and the main action take the full width of the thumb at the bottom of the screen.
- Destructive actions ("Terminar partida") are kept apart from the scoring ones.
- The display fonts (Shrikhand, Bevan, Abril Fatface and Alfa Slab One) are bundled in the app and used only in display moments. All UI text uses SF with Dynamic Type.
- The prototype's score values are not the reference: each Game's rules are in `docs/SPEC.md`.

## Accessibility and use at the table

Decided in [Accessibility and use at the table](https://github.com/facundocapua/scores-app/issues/11).

- **Contrast:** WCAG AA. 4.5:1 for small text and 3:1 for large text and graphics. No dedicated variant for Increase Contrast.
- **Light mode:** the shell follows the system mode. Game worlds are always dark (the Truco end screen inverts anyway).
- **Dynamic Type:** the shell and the text screens scale without limit. The display numbers of the worlds (the Truco total, the Burako tiles) do not scale. The Generala Scoresheet scales up to xxxLarge; from AX1, the category column stays fixed and the Player columns scroll horizontally.
- **VoiceOver:** full support. The matchsticks are read as "Nosotros, 17, buenas 2" (Us, 17, buenas 2) and are adjustable (swiping up or down adds or subtracts a point). Cells are read as "Ana, Full, 30, servido" (Ana, Full house, 30, served). Totals in tiles are read as a number ("1.240, faltan 1.760", 1,240, 1,760 to go).
- **Screen on:** automatic while a Match is open in the foreground, with no option. In the shell, the History and the end screen, normal behavior returns.
- **Orientation:** portrait only.
- **One hand:** frequent actions go in the bottom two thirds. Undo stays in the navigation bar, and every change also raises the **Undo toast** (below). No hidden gestures (no shake to undo).
- **Undo toast:** the same in the three Games. After every change to the Entries (a point, a cell, a Hand, a reorder, from any screen or sheet) a pill appears near the bottom, in thumb reach, in the Game's own colors: "+1 Nosotros · Deshacer", "Full de Ana · Deshacer", "Mano 3 · Deshacer", "Cambio de orden · Deshacer". Tapping "Deshacer" (44 pt target) reverts that change. It hides itself after about 4 s (8 s with VoiceOver on) and repeated changes replace it. After an Undo it says "Deshecho: …" with no button. It is announced to VoiceOver with an accessibility announcement, scales with Dynamic Type and fades instead of sliding with Reduce Motion. It sits above what each Game keeps at the bottom (Burako's "Anotar mano" button, Truco's buttons stay reachable). The Undo button in the navigation bar keeps working and its accessibility label names the change ("Deshacer +1 Ellos"). A toast was chosen over a menu on the button because it reaches the thumb, appears at the moment of the mistake without an extra tap, and one pattern covers the whole-column Truco tap, which can add points by accident.
- **Haptics:** a light tap for each point or cell scored, a success one on finishing and a warning one on undoing. They respect the system setting, with no switch of their own.
- **Reduce Motion:** animations (the matchstick, the tiles, the end inversion) become short fades.

## Share card (result)

- **Format:** 4:5, 360 × 450 pt rendered at 3x (1080 × 1350 px), so it reads well in WhatsApp. It is an image: fixed sizes, no Dynamic Type, and it ignores the system color scheme.
- **World:** the same ground and colors as the Game's result in History (Truco paper with bean-red highlight and Bevan; Generala felt with brass and Abril Fatface; Burako petrol table with yellow, Alfa Slab One and scores in tiles).
- **Layout:** Game and Variant (uppercase) with the date on top, the headline, up to 6 rows (position if more than two Participants, name, score; Team members under the name with up to 3 Participants) and the "Porotos" mark in Shrikhand at the bottom.
- **Button:** "Compartir" under the result card, a native `ShareLink` with the brand tint.

## Player roster (New Match)

- **Chips:** capsule, at least 44 pt high, with a round avatar (the Player's initial in white over a color derived from the name, from a fixed palette of brand bean and world colors; all pass 4.5:1) and the name. A seated chip gets the brand tint, a 2 pt brand border and a badge with the Turn number (a check in Teams), so the state never relies on color alone.
- **"+ Nuevo":** a dashed brand capsule that turns into a text field in place.
- **Rows ("En la mesa"):** Turn number, avatar, name, a remove button and the system drag handle (the list is in edit mode so handles are always visible; in Pairs, also a "Pasar a ..." menu). Avatars stop growing at 40 pt so names keep their room at the largest text sizes; chips wrap.
