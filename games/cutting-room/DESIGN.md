# DESIGN.md: Cutting Room

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Positioning

A quiet, tactile puzzle about cutting story beats into a film. Players merge beats only when a recipe makes a scene. The end-of-run "wrap" turns the leftover board into a poster.

Audience: adults 40+. The age band (40-49, 50-64 or 65+) is not chosen and has not been tested.

## Core loop

Read the board, swipe (or tap an arrow), read the status line, watch the changed cells fade in, repeat. When no swipe changes the board, the film wraps into a poster. Undo and New film stay on the screen.

## Three adjectives

Deliberate. Projected. Tidy.

## Type scale

| Role | Size | Weight |
| --- | --- | --- |
| Kicker (caps) | 16 px | default |
| Title | 28 px | default |
| Poster title / stars | 28 px / 24 px | default |
| Stats, section headings | 18-20 px | default |
| Body, labels, tiles | 16 px (minimum) | default |
| Buttons | 17 px | default |

Text size (100%, 125%, 150%) scales every size above; the design sizes are the 100% values. Tile names use the line breaks in `scripts/tile_labels.gd` (normal at 100%, large at 125% and 150%).

No text is smaller than 16 px (checked in `tests/test_scene.gd`).

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| Booth | #1B1A1F | page background, dark ink |
| Surface | #2A2830 | board tray, panels |
| Surface raised | #3A3742 | buttons, cell edges |
| Surface low | #24222A | empty cells |
| Ink | #F3EBDD | primary text (film-stock cream) |
| Muted | #C9BFAE | secondary text |
| Amber | #F2B233 | accent, primary button, Tier 5 |
| Focus | #FFD35C | keyboard focus ring |
| Tier 1 | #E9DFC9 | base beats |
| Montage | #B9C7D3 | Montage (tier 1 value, steel fill and a broken-bar glyph) |
| Tier 2 | #D9C27A | Plot Twist and friends |
| Tier 3 | #E08A4B | Mind-Bender and friends |
| Tier 4 | #7FB7C9 | Cult Classic, Blockbuster |
| Tier 5 | #F2B233 | Masterpiece |

## Contrast (WCAG ratio)

| Pair | Ratio | Needs |
| --- | --- | --- |
| Ink on surface | 12.3 | 4.5 |
| Ink on raised button | 9.8 | 4.5 |
| Booth on amber | 9.2 | 4.5 |
| Muted on surface | 8.0 | 4.5 |
| Muted on empty cell | 8.6 | 4.5 |
| Amber on booth | 9.2 | 4.5 |
| Booth on Tier 1 / 2 / 3 / 4 / 5 | 13.1 / 9.8 / 6.5 / 7.8 / 9.2 | 4.5 |
| Booth on Montage | 10.0 | 4.5 |

## Spacing

Page gutter 8 px, page top and bottom 8 px, section gap 5 px. Board cells 72 px minimum height, 4 px gaps, a fixed 48 px label column for the acts. Arrow buttons 80 x 48 px in one row. Undo, Next cut, Restart, How to play, Film shelf and the Reduce motion toggle share one wrapping flow (two rows on a phone at 100% text). Every button is at least 48 px tall.

The layout must fit 100% text without scrolling on a 375 x 812 or 414 x 896 phone with notch insets (checked by tools/qa_capture.gd).

## Motion

A changed cell fades in from 35% opacity over 0.18 s with an ease-out curve, and ends at exactly full opacity. A cell where a cut made a tile also gives a press-and-settle: it grows to a peak set by the tier made (`scripts/feel.gd`: Montage 1.04, Tier 2 1.05, Tier 3 1.07, Tier 4 1.10, Tier 5 1.12) over 0.09 s, then springs back to exactly 1.0 over 0.13 s, pivoting at the cell centre. Pops never block input; a new swipe restarts them from 1.0. Reduce motion turns both off and resets every cell to full size. No timers, no idle animation.

## Sound and haptics

None.

## Puzzle feedback

Every swipe that moves something gets a status line: "Cut! +N points" for a recipe merge, "Montage! Two identical beats cut together. +N points" for a Montage, "Cut to black! Two Montages leave the board. +N points" for a cut, "Beats slid and bumped. No recipe matched." for a plain slide, "Nothing moves" for a no-op. A cut takes precedence over a Montage, and both over a recipe merge, when one swipe does several. When a swipe makes a Tier 4 or Tier 5 scene, the status line adds a sentence naming it ("A Tier 4 scene: Blockbuster.").

**Next cut (hint).** The Next cut button names the best swipe for the current board without changing anything: "Try swiping left: Setup meets Payoff and makes a Plot Twist." The best swipe is the one whose merge makes the highest tier (a recipe before a Montage, a cut to black last; ties go left, right, up, down). When no swipe merges anything it says so and suggests opening space. No limit, no cost, nothing recorded (`Rules.hint`, `tests/test_hint.gd`).

**Film shelf.** The Film shelf button shows the last five wrapped films, newest first: title, then genre, star text and score. Empty shelf: "No films wrapped yet. Your posters will wait here." It reads the posters the save already kept; the save format did not change.

**Unreadable save.** If a saved file exists but cannot be read or fails validation, a new film starts and the status line says "Your saved film could not be read, so a new film has started." The bad file is kept as `cutting-room_v1.json.bad`, and the fresh film is saved at once so the notice appears on one launch only. Tiles show name, a shape glyph and the tier, so no meaning depends on colour alone.

## Icon brief

A charcoal booth background with a vertical film strip, sprocket holes and four stacked frames in film-stock tones, cut by an amber splice line. No text, no characters, no real film or studio marks. Drawn by `tools/make_icon.py`.

## Screenshots

Not captured. Visual QA on real phones is still required (portrait 414 x 896 baseline).

## Accessibility

- Text at least 16 px; contrast at least 4.5:1 for all text.
- Name + glyph + tier on every tile; no colour-only cues.
- Swipe, arrow buttons and keyboard all work; Undo is unlimited.
- Restart asks for confirmation.
- Reduce-motion toggle, a button whose label says "on" or "off".
- Text size control (100%, 125%, 150%), saved on this device.
- Board swipes never scroll the page; a swipe that starts outside the board scrolls normally.
- Every button and board cell has a screen-reader name, for example "Act II, Beat 3: Plot Twist, tier 2".
- Tile names are split by hand (`scripts/tile_labels.gd`): hyphens only inside a word, spaces between words, never an engine break. Normal text uses two lines at most; 125% and 150% use up to three, and the cells grow.
- No timers, accounts, ads or network.

## Events (design list, not instrumented)

The game sends no game-specific event funnel. The event list below is a proposal; configured releases separately send only the shared MAU statistics described above.

| Event | When | Fields |
| --- | --- | --- |
| run_start | New film starts (first launch, New film, Restart confirm) | none |
| move | A swipe changes the board | direction, merges, highest tier made |
| undo | Undo restores a move | moves so far |
| hint | Next cut is pressed | found (yes/no) |
| wrap | No swipe changes the board | moves, score, stars, loose threads |
| share | Share poster is pressed | stars |
| shelf_open | Film shelf opens | films on the shelf |
| settings | Text size or reduce motion changes | setting, value |
| save_reset | A saved film could not be read | none |
