# Count Burako tiles on device with Apple Vision, behind a decision gate

The Hand calculator can count the points of the Tiles melded and the Tiles in hand with the camera (SPEC §4.3, issue #50). Recognition runs entirely on the phone, offline, with Apple frameworks only, and the frame never leaves memory.

The pipeline separates a pure core from the camera and Vision layer:

- **Core (pure, tested):** tile groups and points, the tally across shots, the doubt model (a 6 or 9 of unknown orientation, a shape that may not be a tile) that blocks the total, the interpretation of raw measurements into tiles (a tile-shaped thing with no number is a joker; 6 and 9 are told apart by the underline and by the orientation of the neighbors in the same meld) and the text of the test-mode log.
- **Segmentation:** plain pixel work, no Vision: an ivory mask relative to the brightest part of the frame, connected blobs, the smallest rotated rectangle around each, and a split of long blobs by the tile proportions, because melded tiles touch and look like one long rectangle. Cheap enough to run a few times per second on the live preview.
- **Reading:** each tile is straightened and cut out, its printed number is isolated as black ink on white (with the underline taken off) and read with Vision text recognition at both the fast and the accurate level, upright and turned 180 degrees. Single slab-serif glyphs are read unevenly by either level alone, which is why both run.

The recognizer cannot be trusted blindly, so the review is mandatory and every uncertain tile is a doubt that blocks the total until the user decides.

## Decision gate

The owner takes about 20 varied shots (light, long and short melds, tiles in hand, both sides of the table) with the "Modo prueba del contador" on, which keeps the shots and a log of detected against corrected counts. If Vision gets about 95% of the tiles right in good light, it stays. Otherwise a small Create ML object detector is trained with those shots plus new ones (a follow-up issue); the interfaces stay the same, because the interpreter only needs raw tiles.

Numbers measured before the gate are on **synthetic images** (rendered ivory tiles with Alfa Slab One numbers, noise, blur and dimming), not on real tiles, and are only a regression guard.

## Considered Options

- **Train a Create ML detector first:** likely better on real tiles, but there are no real shots to train on yet.
- **A third-party OCR or a cloud service:** against the offline, no-dependency, nothing-leaves-the-phone promise.
- **Read the number on the whole frame:** melded tiles would merge into one string and lose the tile boundaries.

## Consequences

The camera needs the usage string and an update to the privacy page. The test mode and its folder are temporary and meant to be deleted after the gate. Real accuracy is unknown until the owner measures it on a device.
