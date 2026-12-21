# Dust & Gold: design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Positioning

**The player gets** a quiet garden-building puzzle with a clear target for each of sixty gardens. **It is for** adults 40+; the age bands (40–49, 50–64, 65+) are not yet tested, so fit is `not validated`.

The garden ages while you play. The concept is impermanence (anicca): nothing placed stays fresh. The game shows ageing through play and makes no claim about benefit to the player's wellbeing, mood or cognition.

## Three adjectives

- **Patient**: nothing is timed; the garden changes only when you act.
- **Candid**: ageing, dust, the target and the value of a sweep are shown on screen, not behind a penalty screen.
- **Unhurried**: a two-tap Sweep, and no streaks, rewards or counters ticking down.

## Loop

Choose a tile → tap an empty square (one turn; every tile ages one turn) → read the board and the stats → place again, or Sweep (two taps, banks points, clears the garden) → when banked points in this garden reach the target, the garden passes and the next opens; when placements run out, the garden is taken as it stands and banked. Points unlock palettes.

## Design system

- **Typeface**: Literata (variable, `fonts/Literata-Variable.ttf`), by The Literata Project Authors, SIL Open Font License 1.1 (`fonts/OFL.txt`). Regular for body text; weight 700 for titles and buttons. It is set as the theme's default font and as `theme/custom_font` in `project.godot`, and custom draws use the same face through `UiTheme.body_font()`.
- **Shape**: crisp corners (radius 2 px), 1 px umber hairline edges, no shadows. Focus is a 3 px deep-gold edge; the selected tile is a 3 px ink edge on the pressed fill.
- **Icon**: a pale sand arc sweeps round a deep umber field, and through the cleared lane a bright gold seam shows, jagged like a mended crack. It refers to the Sweep: dust is cleared, and what is revealed underneath is kept. The art is original (`tools/make_icon.py`), with no text.
- **What sets it apart**: a warm ochre-sand and lacquer-and-gold look with bookish type, the only one in the set built on ochre sand, umber and gold, with near-square corners and hairline edges.

| Token | Hex | Role |
| --- | --- | --- |
| `PAPER` | `#EDE1C6` | Ochre sand ground behind all text (12.1:1 with ink) |
| `INK` | `#2A2218` | Umber text and outlines |
| `BUTTON_FILL` | `#F7EFDC` | Lighter sand button face |
| `BUTTON_HOVER` | `#EFE4CB` | Button hover |
| `BUTTON_PRESSED` | `#DCCBA3` | Button pressed; selected tile fill |
| `BUTTON_DISABLED` | `#DDD3BC` | Disabled button face |
| `DISABLED_INK` | `#5E5443` | Disabled button text (5.0:1) |
| `FOCUS_RING` | `#8A6512` | Text-safe deep gold: focus edge and scroll grabber (4.1:1 on paper) |
| `EDGE` | `#5A4A34` | Umber hairline on buttons and tracks |
| `GOLD_BRIGHT` | `#D4A93A` | Decorative gold for the icon seam only; never text |

Colours are named in `scripts/palette.gd`, and the contrast pairs checked by `tests/test_contrast.gd` are listed there too.

## Palette

Sand is the default. Each garden palette is an original set, named in `scripts/palette.gd` and read by `scripts/palettes.gd`. Sand's plot is a lighter sand (`#F6EEDB`) so it stands off the ground.

| Role | Sand | Intent |
| --- | --- | --- |
| Plot (garden square) | `#F6EEDB` | Lighter than the ground, so tiles stand out |
| Stone | `#6E6257` | Filled circle |
| Reed | `#4A7040` | Triangle |
| Pool | `#2F5F78` | Ring |
| Dust | `#8A8478` | Fade target only; dust squares also show ink dots and the word "dust" |

Other palettes (Moss, Koi, Moon) keep the same roles and shapes. Tiles never rely on colour alone.

## Type

- Title 34 px, body and buttons 22 px, small notes 18 px at 100% text. Text scales to 125% and 150% through one Theme.
- Buttons at least 56 px tall. Board squares are 48 px or more at 320 px wide.
- Labels and buttons wrap onto lines; single-word buttons never break inside a word.
- One-line header (title and Menu). The board and the controls needed to play fit on the first screen at 100% text on every phone and tablet size; in landscape the board and controls sit side by side. The page scrolls vertically; nothing scrolls sideways.
- A first-run How to play overlay (centred, 90% of the screen, Close button) opens on the first launch; the full text is in the Menu. While it is open, the controls behind it are hidden.
- Status chips above the board: garden, beauty, peak, banked against target, placements left, dust against lock. Each has a small shape glyph and text.

## Signature interaction

Sweep is a plain button of the same weight as the tile picker: no accent colour. It needs a second tap, and its label says what it will do. The status line shows what a sweep would bank right now. Restart lives in the Menu and takes two taps, so a mis-tap does not cost the run. Undo, on the same row as Sweep, takes back the last placement only: one step, never a Sweep, never the placement that ends the attempt. The step is saved with the attempt; a damaged step is dropped and the attempt kept. The board never animates a countdown.

## Shape and word cues

- Stone: filled circle. Reed: triangle. Pool: ring.
- New tile (not yet past half its dust age): shape and the word **new** under it.
- Aging tile (past half its dust age): a thin ink halo around the shape, a faded tint, and the word **aging**.
- Dust: a cluster of ink dots on the square and the word **dust**. Dust blocks the square.
- The word under a tile is fitted to the square, so it stays readable at 320 px and 150% text.

## Gardens

Sixty gardens in six stages of ten (`scripts/gardens.gd`):

| Stage | Gardens | Board | Tiles | Dust age (turns) | Placements (share of squares) | Target (share of sweep result) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 1–10 | 4 × 4 | 2 | 7 | 2.2 → 2.0 | 0.30 |
| 2 | 11–20 | 4 × 4 | 3 (sometimes 2) | 6–7 | 2.0 → 1.9 | 0.33 |
| 3 | 21–30 | 5 × 5 | 3 (sometimes 2) | 6 | 1.9 → 1.7 | 0.37 |
| 4 | 31–40 | 5 × 5 with 3 holes | 3 (sometimes 2) | 5–6 | 1.7 → 1.6 | 0.38 |
| 5 | 41–50 | 6 × 6 | 3 (sometimes 2) | 5–6 | 1.6 → 1.5 | 0.40 |
| 6 | 51–60 | 6 × 6 with 4 holes | 3 (sometimes 2) | 4–6 | 1.5 → 1.4 | 0.42 |

Each garden's lock is half its playable squares. Targets are fixed in `TARGETS` and were calibrated with scripted players (`tests/sim_policies.gd`); `tests/test_levels.gd` re-checks every garden. These are design numbers from a scripted player, not from people.

## Garden plan

Each stage brings one new thing, first where it is cheap, then under a tighter budget. Gardens carry a short name and sit in a named group (names in `scripts/gardens.gd`, shown on the Gardens page with the group's "new here" line).

| Stage | Group | New here | Then under pressure |
| --- | --- | --- | --- |
| 1 (1–10) | Courtyard | Stone and Reed, ageing, dust and the Sweep on a 4 × 4 garden | Budget falls from 2.2 to 2.0 placements per square |
| 2 (11–20) | Well Court | Pool tiles; a few gardens age a turn faster | Target rises to 0.33 of the sweep result |
| 3 (21–30) | Terrace | A 5 × 5 garden | Budget 1.9 → 1.7 |
| 4 (31–40) | Rock Garden | Holes on the edge of the garden | Ageing 5–6 turns |
| 5 (41–50) | Hall Lawn | A 6 × 6 garden | Budget 1.6 → 1.5, target 0.40 |
| 6 (51–60) | Old Cloister | Holes on 6 × 6 and the fastest ageing (4–6 turns) | Target 0.42 |

No garden is a deliberate breather yet (checklist L6): the first garden of each stage is not easier than the last of the one before. `tests/test_symmetry.gd` checks that no two gardens open the same under rotation or reflection.

## Feedback tiers

| Moment | Feedback |
| --- | --- |
| Tap a tile button | Pressed fill and a 3 px ink edge on the selected tile |
| Place a tile | Tile appears at once; older tiles ease towards their faded look (Pace sets the speed) |
| Undo placement | Board returns to how it was before the last tile; status line says so |
| Sweep | Board clears; status line names the points banked and any palette unlocked |
| Pass a garden | Gold seam card over the board (the largest moment); a tap closes it |

Reduce motion shows every end state at once. Nothing flashes.

## Events (design only)

This build does not record or send the game-specific event funnel listed below. If store-provided analytics are ever not enough, these are the only events worth defining, and each would need a privacy review first: first launch, garden start, sweep (value banked), garden passed, garden taken as it stands, undo, hint shown, settings changed.

## Accessibility notes

- Every action is a single tap, except the Sweep's confirmation. Drags never scroll the page while started on the board.
- Pace (Slow or Normal) only changes how fast the fading looks. It never changes the rules.
- Reduce motion turns off all decorative animation: the fading jumps straight to its state. The board's motion flag follows the setting, and a seeded outcome is identical with it on or off (test_scene).
- Every control is text-labelled; the selected tile is marked `[x]`. The board announces its counts as its accessible name.
- Strong contrast (Menu) makes disabled text full ink, gives buttons a 2 px ink border, square edges a 3 px ink line, tiles an ink outline, dust full-ink dots and captions bold. Every text pair is at least 9.7:1 (`STRONG_TEXT_PAIRS`, test_strong_contrast). Sizes do not change, so the layout does not move.
- A passed garden shows a deep umber card over the board: a gold seam (paper edge, gold core) draws left to right in 0.9 s with an ease-out, under the garden's name and result in paper text (12:1). A tap on the board closes it without placing; tile buttons, Undo and Sweep close it too. With Reduce motion the seam is complete at once.
- Not yet covered: sound, haptics, and screen-reader testing with VoiceOver or TalkBack.
