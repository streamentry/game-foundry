# The Second Arrow (MM-002)

Godot 4.7.2 research prototype, not a release. Demand, adults 40+ fit and comprehension are **not validated**. No playtests with players have been run.

Based on the parable of the two arrows (Sallatha Sutta) as a metaphor: the first arrow is pain that happens to you, and what you add afterwards is up to you. The game describes what the player does and makes no health, mood, cognition or benefit claims.

Status: playtest-ready build for a web preview and a 5-minute session (see `docs/playtest.md`). Store listing is a draft (`docs/store/`). Nothing is approved for release.

## How to play

- The first screen is the play screen. The first **Start** press opens How to play as an overlay; **Got it** starts the run. The **Menu** button (top right, or beside the board in landscape) restarts the stage, opens **Choose a stage**, shows How to play again, or opens **Settings**. There are 60 stages; stage 1 is open and each win opens the next one at the same pace.
- A **First Arrow** (Cold, Illness, Loss, Injury) appears at the top with a countdown and always lands.
- During the countdown press **ABSORB** or **DODGE (brace)**, or press neither. The First Arrow lands either way.
- **Second Arrows** drift toward the centre. Tap one on the ridge to clear it, or press **DISSOLVE NEAREST** to clear the one closest to the centre.
- **Start** runs the clock; **Pause** stops it. Nothing moves while paused, and actions need a running clock.
- Steadiness is the arc in the centre and the number in the status line. An arrow reaching the centre, or a landing, lowers it. At zero the run ends.
- Clear every wave to finish a stage. **Restart this stage** is in the Menu. Leaving a stage saves it, and the app opens on that stage next time.
- **Settings** (from the Menu): pace (Slow or Normal), text size (100, 125 or 150 percent) and reduce motion. Reduce motion draws and taps arrows on straight approach lines (the same radius and approach angle; no curve or sway). It changes nothing in the rules, and test_scene checks that a seeded run is identical with it on or off. The game has no pulsing rings, shakes or tweens to remove.

Hints: after two losses of the same stage at the same pace, a hint line appears (a question). After four losses it becomes plainer.

## Stages

Stage *i* is a pure function of its index (`scripts/stages.gd`): the same seed and settings every time.

- Waves: 6 at stage 1, rising by one every five stages to 17 at stage 60.
- Normal arrow speed: 0.9 times the base at stage 1, rising to 1.3 at stage 60.
- Wave gaps: 1.0 times the band at stage 1, shrinking to 0.9 at stage 60.
- Curve and wobble share: from 15 percent to 40 percent of Second Arrows.
- Slow pace uses the same stage with its fixed slow drift, which is always slower than Normal, and its gaps stay 1.5 times longer.
- Spawn counts per landing come from the rules (absorb 1–2, untouched 2–3, dodge 4–6). A spawn bonus exists in the rules and applies to Normal only; it is 0 in every stage (see tuning notes).

## Verify

From this folder (`games/second-arrow`), with `G` set to the Godot 4.7.2 binary:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 400 $G --headless --path . --script res://tests/$(basename $t); echo "exit $?"; done
# Screenshots need a window (not headless); takes about 25 seconds:
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Last local run (macOS, Godot 4.7.2 stable, 2026-11-29), exit 0 each, no SCRIPT ERROR, Parse Error or ERROR lines:

| Script | Result |
| --- | --- |
| `tests/test_contrast.gd` | Contrast: 9 checks, 0 failures |
| `tests/test_fold.gd` | Fold audit: 90 checks, 0 failures (board and primary controls fully visible at 100 percent on 10 viewports; at least 40 percent of the board visible at 150 percent) |
| `tests/test_layout.gd` | Layout audit: 760 checks, 0 failures (first screen, 10 viewports, text 100 and 150 percent) |
| `tests/test_levels.gd` | The Second Arrow levels: 618 checks, 0 failures |
| `tests/test_progress.gd` | The Second Arrow progression: 48 checks, 0 failures |
| `tests/test_rules.gd` | The Second Arrow rules: 5275 checks, 0 failures |
| `tests/test_scene.gd` | The Second Arrow scene: 127 checks, 0 failures |

Screenshots: `docs/screenshots/` holds the kit capture of the first screen (the play screen) at 10 viewports, 100 and 150 percent. Looked at: 320×568 at 100 and 150 percent, 568×320 landscape at 100 percent, 896×414 at 150 percent, 1024×1366 at 100 percent. Fixed while looking: the ABSORB label clipped at 150 percent (the pair now wraps), and the header Menu button wrapped to one character per line.

### Twist evidence (test_levels, per stage)

- **Slow, absorb and dissolve** (one tap every 2 s on the nearest arrow): wins all 60 stages. Lowest steadiness on any stage in any bucket: 19.0 (no arrow reaches the centre).
- **Slow, dodge every time** (same cadence): loses all 60 stages.
- **Normal, absorb and dissolve**: wins all 60 stages.
- **Normal, imperfect** (absorbs every First Arrow, taps every 2.5 s and 3 s alternately, one tap in five misses): loses 33 of the 41 stages from stage 20 on, well above the 20 percent bar.
- `test_rules.gd` still proves the seed-level twist on 20 seeds (dodging loses on every seed where absorbing and dissolving wins).

### Difficulty ramp

| Stage bucket | Normal imperfect win rate | Slow absorb lowest steadiness | Normal absorb win rate |
| --- | --- | --- | --- |
| 1–10 | 80% (8 of 10) | 19.0 | 100% |
| 11–20 | 60% (6 of 10) | 19.0 | 100% |
| 21–30 | 40% (4 of 10) | 19.0 | 100% |
| 31–40 | 20% (2 of 10) | 19.0 | 100% |
| 41–50 | 20% (2 of 10) | 19.0 | 100% |
| 51–60 | 0% (0 of 10) | 19.0 | 100% |

The last bucket is steep for imperfect play: every late stage is lost by the one-in-five-miss cadence. Careful play (absorb, tap every 2 s) still wins every stage.

These are simulated policies with fixed tap cadence, not human play. The imperfect policy is deterministic (every fifth tap misses). Real tap timing will differ.

### Tuning notes

- The first Normal ramp made careful play lose on most late stages, because a spawn bonus pushed bursts of three arrows past the tap rate. The bonus is now Normal-only and zero in the stages. Difficulty comes from speed, gaps and waves.
- Slow pace is never stricter than Normal: a test checks drift, shortest and longest gaps, and warning time.

## Not built yet

- Sound and haptics (a win draws a static ring and stones, plus a text line).
- An undo for taps (taps are final; restart resets the stage).
- Analytics, daily play and themes (badges and stage names exist).
- A grayscale or colour-blind check (a high-contrast board option exists).
- Device runs: no iPhone, Android phone or iOS Simulator run; the Godot 4.7.2 simulator library is x86_64-only.
- Store icon, screenshots from a device, review notes, translations, and the owner's privacy and age declarations.
- Playtests with adults 40+ (`docs/playtest.md` is written; no sessions have run).

## Credits

Manrope by The Manrope Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).

## Files

- `scripts/second_arrow_rules.gd`: pure rules (no nodes, no input, no OS time). Default and per-stage configs, hint tiers, save validation.
- `scripts/stages.gd`: the 60 stages.
- `scripts/progress.gd`: settings, stage wins, losses, first-run flag, resumable run, version 1 migration.
- `scripts/copy.gd`: every explanation. `HOW_TO_PLAY` and hints must not contain a phrase from `HIDDEN_RULE_WORDS`.
- `scripts/palette.gd`: colours, the Theme, text sizes, and the text pairs checked for contrast.
- `scripts/main.gd` and `scripts/*_page.gd`: the root, the play screen (with How to play and Menu overlays), stage select and settings. `page.gd` is the shared frame.
- `scripts/ridge_board.gd`: the board. Taps dissolve arrows; touch drags that start on it are consumed so the page does not scroll.
- `scripts/safe_area.gd`: copied from one-path; insets the content control for notches.
- `docs/game-qa-master-checklist.md`: the QA checklist with a status for each item.
- `docs/playtest.md`, `docs/store/en-US.json`, `docs/store/STORE.md`: session script, store draft, store view.
- `export_presets.cfg`: the Web Playtest preset only.
