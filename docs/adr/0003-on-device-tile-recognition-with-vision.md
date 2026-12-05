# Count Burako tiles on device with Apple Vision, behind a decision gate

The Hand calculator can count the points of the Tiles melded and the Tiles in hand with the camera (SPEC §4.3, issue #50). Recognition runs entirely on the phone, offline, with Apple frameworks only, and the frame never leaves memory.

The pipeline separates a pure core from the camera and Vision layer:

- **Core (pure, tested):** tile groups and points, the tally across shots, the doubt model (a faint circle, ink that is neither a number nor a face, a 6 or 9 whose orientation cannot be settled) that blocks the total, the interpretation of raw measurements into tiles (a circle with a face and no number is a joker) and the text of the test-mode log.
- **Finding tiles by their circle:** every tile has a shallow embossed circle on one half and the number on the other (the joker has a face drawing instead of the number). The circle is found with a circular Hough transform over weak edges only (the ring is a few gray levels deep; printed ink and tile outlines are strong edges and do not vote), then checked: its inside is plain ivory and its rim carries no ink, which rules out the bowls of 6, 8, 9 and 0. It needs no color contrast against the table, so it works on a white table, and one circle is one tile, so touching tiles of a meld split by themselves. Plain pixel work, cheap enough for the live preview.
- **Orientation and size from the circle:** the circle sits on the tile's long axis, 1.7 radii from the end, and a tile is 4.8 radii wide and 6.8 tall. The direction of the tile's sides comes from the edges around the circle (modulo 90 degrees). Of the four candidate directions, the number is on the one whose crop (from 1.15 to 5.6 radii out from the circle) holds the most printed ink, centered across the tile. That crop is cut out of the full-resolution frame, turned upright and read.
- **Reading:** Vision text recognition, accurate level first and fast as a fallback, then the same crop as black ink on white. Because the circle fixes which way is up, a 6 is not a 9; and since text recognition mixes the two up even on an upright crop, the 6 or 9 is decided by where the closed loop of the glyph sits (top = 9, bottom = 6). A circle whose number-side crop has a squarish, face-sized mass of ink and no readable number is a joker.

The recognizer cannot be trusted blindly, so the review is mandatory and every uncertain tile is a doubt that blocks the total until the user decides.

## Decision gate

The owner takes about 20 varied shots (light, long and short melds, tiles in hand, both sides of the table) with the "Modo prueba del contador" on, which keeps the shots and a log of detected against corrected counts. If Vision gets about 95% of the tiles right in good light, it stays. Otherwise a small Create ML object detector is trained with those shots plus new ones (a follow-up issue); the interfaces stay the same, because the interpreter only needs raw tiles.

### Change before the gate: tiles are found by their circle

The first design found tiles by their ivory color against a darker table and told 6 from 9 by an underline printed under the number. The owner's first real photos showed both assumptions were wrong: on a white table there is no color contrast (1957 found 8 bogus regions, 1958 found 1 and 1959 labeled both tiles joker), and the real tiles have no underline, only the embossed circle. The segmenter and the underline detector were removed. On the three real photos (23 tiles, white table, rotations of 90 and 180 degrees, a 6 seen upside down, a joker) the circle design reads every tile correctly.

Three photos is a tiny set and the design was shaped on them, so this proves nothing about 95%. The owner's 20 shots with the test mode remain the gate, and a Create ML detector remains the fallback if Vision cannot reach about 95%.

Numbers measured on **synthetic images** (rendered ivory tiles with the circle, sans numbers, noise, blur and dimming) say little about real tiles and are only a regression guard. The three real photos live in the test fixtures with a ground-truth file, and `RealPhotoTests` reports found, correct, asked and wrong per photo; the owner's shots should be added there.

## Considered Options

- **Train a Create ML detector first:** likely better on real tiles, but there are no real shots to train on yet.
- **A third-party OCR or a cloud service:** against the offline, no-dependency, nothing-leaves-the-phone promise.
- **Read the number on the whole frame:** melded tiles would merge into one string and lose the tile boundaries.

## Consequences

The camera needs the usage string and an update to the privacy page. The test mode and its folder are temporary and meant to be deleted after the gate. Real accuracy is unknown until the owner measures it on a device.
