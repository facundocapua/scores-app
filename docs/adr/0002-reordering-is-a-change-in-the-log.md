# Reordering Players is a change in the Match's log

Generala and individual Burako let the scorekeeper change the Player order mid-Match (SPEC §6.4). Entries refer to a Participant by its position, and the Generala Turn is derived by replaying the Entries, so the reorder cannot just renumber the Participants: the Turn would jump, and Undo would not know about it. The reorder is recorded as one more change in the Match's `EntryLog`, next to adding, editing and removing Entries (ADR 0001).

- Applying a reorder relabels every Entry to the new positions and renumbers the Participants. The log keeps the Entries from before, so Undo puts back both.
- For the Turn, the log keeps a `TurnAnchor`: "after the first N Entries, this Player is rolling". The replay of `Generala.turn` jumps to the anchor and continues from there following the new order, so whoever was rolling keeps rolling. Only the last reorder's anchor matters, because the Turn is a function of the filled cells and the anchor, not of the old order.
- The Match undoes a reorder by renumbering the Participants back; a half-entered Burako Hand (the draft) is permuted in both directions.
- Games opt in through `ReorderableGame` (Generala and Burako). Truco does not, and pairs in Burako do not offer it in the UI.

## Considered Options

- **Renumber Participants and relabel Entries without recording it:** the Turn jumps and Undo cannot revert it.
- **Keep Entries pointing to a stable seat id and store a separate display order:** nothing is relabeled, but every screen and every computation would translate ids to positions, for a rare action.
- **Store only a turn offset instead of the anchor:** breaks as soon as a cell is corrected.

## Consequences

Stored data stays compatible: `anchor` is optional and the new change case is only written by a reorder, so Matches saved before this decode as they were (a test covers it). Older app versions cannot read a log with a reorder in it, which is irrelevant for a local-only app. The History reads the Participants and Entries as they are, so a finished Match shows the final order, not the one it started with. If a cell is cleared after a reorder so that there are fewer Entries than at the anchor, the anchor applies at the end of the replay: the Turn is a guide, not a lock.
