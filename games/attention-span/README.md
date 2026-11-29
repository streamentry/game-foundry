# Attention Span (GF-109)

**Prototype, age fit not validated, demand unknown.** A turn-based sliding merge puzzle with one new rule: noise tiles count down and rot into dead Doomscroll blocks unless a focus tile pauses them. Part of the ten-variant merge-grid research set in `docs/ideas/merge-grid-variants-2026-11-29.md` (section 3.9). Playful satire of feed culture, not therapy, training or a health product.

## Run and test

Open `games/attention-span/project.godot` in Godot 4.7.2 and press F5, or from the repo root:

```bash
G=/path/to/Godot.app/Contents/MacOS/Godot
$G --headless --path games/attention-span --editor --import --quit
$G --headless --path games/attention-span --script res://tests/test_rules.gd
$G --headless --path games/attention-span --script res://tests/test_progress.gd
$G --headless --path games/attention-span --script res://tests/test_scene.gd
$G --headless --path games/attention-span --script res://tests/test_safe_area.gd
$G --headless --path games/attention-span --script res://tests/test_sim.gd
```

Icon regeneration: `python3 games/attention-span/tools/make_icon.py` (PIL). Contrast figures: `python3 games/attention-span/tools/contrast.py`.

## Rules in one paragraph

4x4 board. Swipe, arrow buttons or arrow/WASD keys slide tiles; equal noise tiles (Clip, Meme, Hot Take) merge once per move. Noise counts down on each move that changes the board; at zero it becomes a fixed Doomscroll wall. Thread (tier 4) has no timer. Focus tiles (Essay and above) pause the noise beside them and clear adjacent Doomscroll when created. Game over when no swipe changes the board. Gentle pace (the default) gives 6 moves of countdown; Standard gives 4. Gentle became the default on 2026-11-29 because on Standard even a greedy simulated player rarely reached a focus tile (greedy median 34 moves Standard vs 54 Gentle).

## Not verified

- No physical phone, no accessibility tooling run, no screen-reader pass.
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

`user://attention-span_v1.json`: best score, pace, reduce-motion, and the current run. Atomic temp-and-rename write. Any invalid or tampered data resets the whole file to a fresh document.
