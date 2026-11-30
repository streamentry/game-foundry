# Attention Span (GF-109)

**Prototype, age fit not validated, demand unknown.** A turn-based sliding merge puzzle with one new rule: noise tiles count down and rot into dead Doomscroll blocks unless a focus tile pauses them. Part of the ten-variant merge-grid research set in `docs/ideas/merge-grid-variants-2026-11-29.md` (section 3.9). Playful satire of feed culture, not therapy, training or a health product.

## Run and test

Open `games/attention-span/project.godot` in Godot 4.7.2 and press F5, or from the repo root:

```bash
G=/path/to/Godot.app/Contents/MacOS/Godot
$G --headless --path games/attention-span --editor --import --quit
for t in test_rules test_progress test_scene test_safe_area test_sim test_greedy_sim test_glyphs test_touch test_access test_fit test_palette test_features test_undo_fuzz; do
  $G --headless --path games/attention-span --script res://tests/$t.gd || echo "FAILED $t"
done
```

Each file exits 0 when every check passes. Output lines: `Rules:`, `Progress:`, `Scene:`, `safe area checks=`, `Sim:` (with the per-pace medians), `GreedySim:` (with the greedy and random medians), `Glyphs:` (with the glyph set checked), `Touch:`, `Access:`, `Fit:`, `Palette:`, `Features:`, `UndoFuzz:` (with the number of undo steps checked).

| File | What it checks |
| --- | --- |
| `tests/test_rules.gd` | Every rule, immutability, determinism, the PRNG and validation |
| `tests/test_progress.gd` | Save and load, atomic write, tamper reset, text size (missing or bad values fall back to 100%) |
| `tests/test_scene.gd` | The scene builds, keys, arrow buttons, drags, Undo, restart, pace, relaunch |
| `tests/test_safe_area.gd` | Safe-area inset math and that the root scroll is wired to it |
| `tests/test_sim.gd` | 200 seeded random-policy games per pace; every state stays valid |
| `tests/test_greedy_sim.gd` | Measurement only: 200 seeds per pace under a greedy and a random policy |
| `tests/test_glyphs.gd` | Every displayed character exists in the bundled fallback font (no system fallback) |
| `tests/test_touch.gd` | Real touch and emulated-mouse swipes move the board and never reach the page; a drag from outside does not move it; autoplay is inert without `QA_AUTOPLAY` |
| `tests/test_palette.gd` | Every text pair in the standard palette is at least 4.5:1 and in the high-contrast palette at least 7:1; edges and the pause outline at least 3:1 |
| `tests/test_features.gd` | The reset notice shows once after an unreadable save; Today's board is the seeded board for the date and survives a restart of the same date; the High contrast switch swaps the palette, rebuilds the screen and saves |
| `tests/test_undo_fuzz.gd` | Checklist G4: 50 seeded games through the real scene, about 1,100 undo steps; every undo restores the exact earlier state and leaves a valid one; a no-op swipe adds no undo step |
| `tests/test_fit.gd` | Every tile line at 100/125/150% text is measured with `Font.get_string_size` and fits its label with at least 6 px spare; cells keep their width; tile text is at least 16 px |
| `tests/test_access.gd` | Every visible control has a spoken name; every cell names its row, column and state; reduce motion; text size rebuilds the screen without losing the run |

Layout capture (windowed, not headless). It writes the 20 committed PNGs to `docs/screenshots/` and must print `QA_LAYOUT_DONE shots=20 issues=0`:

```bash
$G --path games/attention-span --script res://tools/qa_capture.gd -- --out=$PWD/games/attention-span/docs/screenshots
```

Contact sheets (from the repo root, shared script `tools/qa_contact_sheet.py`): `python3 tools/qa_contact_sheet.py games/attention-span/docs/screenshots /path/to/attention-span_t100.png t100`, and the same with `t150`.

`tools/qa_capture.gd` is the shared merge-grid copy, unchanged.

iOS Simulator smoke check (builds the iOS debug export on the SSD, launches with `QA_AUTOPLAY=20`, and saves `docs/screenshots/ios-sim.png`). Not run yet for this build:

```bash
tools/godot_ios_sim_check.sh attention-span 20
```

Debug autoplay: with `QA_AUTOPLAY=N` in a debug build, the game makes N changing moves through real touch events and prints `QA_AUTOPLAY_DONE moves=N`, also writing `user://qa_autoplay_done.txt`. A run that ends early starts the next seed (`20261129 + runs`). It is never active in release builds or without the variable.

Icon regeneration: `python3 games/attention-span/tools/make_icon.py` (PIL). Contrast figures: `python3 games/attention-span/tools/contrast.py`.

Store listing draft: `docs/store/en-US.json` (master) and the generated `docs/store/STORE.md` (`python3 tools/store_catalog/store_docs.py attention-span`). It is not submitted.

QA checklist with a status and evidence for every item: `docs/game-qa-master-checklist.md`.

## Measured medians (200 seeds per pace, changing moves)

| Policy | Standard (4 moves) | Gentle (6 moves, default) |
| --- | --- | --- |
| Random (`test_sim.gd`, seeded random swipes) | 25 | 31 |
| Greedy (`test_greedy_sim.gd`, optimistic one-ply look-ahead) | 34 | 54 |

Greedy is a measurement, not a player. Its look-ahead sees the seeded spawn, so it is optimistic.

## Controls and accessibility

- Swipe (40 px minimum), four labelled arrow buttons (Left, Up, Down, Right), or arrow keys and W A S D.
- Text size 100%, 125%, 150% (saved). Layout wraps at larger sizes and scrolls rather than clipping.
- High contrast (saved, off by default): black text, darker tile edges, a darker focus-7 fill. Shapes and names are unchanged.
- Reduce motion stops the cell pulse. Nothing else moves on its own.
- Today's board: the Restart dialog offers "Today's board" beside "New run", and the run-over panel has the same button. Everyone gets the same board on the same local date. No timer, no streak.
- An unreadable save starts fresh with one calm sentence in the status line.
- Tiles show a drawn shape, the name and the tier number. Paused tiles have a heavy outline and the word "paused". Doomscroll has a cross and the words "dead block".
- Spoken names: "Row 2, column 3: Clip, tier 1, rots in 3 moves, paused by focus", "Row 1, column 1: Doomscroll, blocked", "Row 1, column 2: empty".

## Rules in one paragraph

4x4 board. Swipe, arrow buttons or arrow/WASD keys slide tiles; equal noise tiles (Clip, Meme, Hot Take) merge once per move. Noise counts down on each move that changes the board; at zero it becomes a fixed Doomscroll wall. Thread (tier 4) has no timer. Focus tiles (Essay and above) pause the noise beside them and clear adjacent Doomscroll when created. Game over when no swipe changes the board. Gentle pace (the default) gives 6 moves of countdown; Standard gives 4. Gentle became the default on 2026-11-29 because on Standard even a greedy simulated player rarely reached a focus tile (greedy median 34 moves Standard vs 54 Gentle).

## Not verified

- No physical phone and no iOS simulator run for this build. Notched-device screenshots not taken.
- No VoiceOver or TalkBack pass. Names are tested in code (`tests/test_access.gd`) only.
- No real-player playtest with adults 40+ (the falsification test in the merge-grid spec is still to be run).
- Trademark clearance of "Attention Span" not run. Name is a working title.

## Research status

- Testable advantage: does one explainable rule (noise decays, focus pauses it) keep adults 40+ wanting another run more than the plain merge loop? Falsified if fewer than 3 of 5 testers explain the rule in their own words or want another run.
- Simulation (200 seeded random-policy games per pace, `test_sim.gd`): standard median 25 changing moves, gentle median 31. Standard is under the spec's 30-move stop-rule threshold. A random policy is not a skilled player, but treat this as a warning to test with humans before any tuning. Rules are not tuned; the spec fixes them.
- Demand: unknown. No keyword, store or retention data. No broad market metric is evidence of demand among adults 40+.

## Strongest criticism

1. The core mechanic is a familiar sliding-merge loop with a timer-like decay. The new rule may be seen as a gimmick rather than a difference that matters.
2. The moralizing tone is a real risk: a game that "rots" your noise and rewards focus can read as preachy, scolding players about their phone habits. The satire must stay light, and the rule must never imply that play itself is bad for the player.
3. Random-policy numbers do not show difficulty for real players, and the pace settings have not been tested for fairness.
4. Undo history is kept only in memory; closing the app clears it (the current run is saved).

## Persistence

`user://attention-span_v1.json`: best score, pace, reduce-motion, high-contrast, text size and the current run. Atomic temp-and-rename write. Any invalid or tampered run or setting resets to a fresh document; a save without a text size loads at 100%.
