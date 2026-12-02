# Empty Boat

Godot 4.7.2 prototype (MM-005) for research, not a release. Demand, age fit for adults 40+, and any effect on wellbeing are **not validated**. No playtest has been run.

Empty Boat is a river run about letting go. The boat starts loaded with five pieces of cargo. Pieces can only be let go when the boat is calm, and each drop needs stillness first, so you cannot shed everything at once. Sixty stretches of river get busier as you go.

## How to play

- Hold **< Left** or **Right >** to steer, or press and drag on the river. Gestures on the river never scroll the page.
- The **piece buttons** drop one piece each. A dropped piece becomes a "left behind" chip, so the grid never moves. A piece button works when the message above the river says the boat is ready. When it is not, that message says why:
  - *Steering* — release the controls for the drift window (1.5 s on Normal, 1.2 s on Slow). The stillness bar fills while you wait.
  - *Wait* — the cooldown after a drop (3 s on Normal, 2.5 s on Slow). The cooldown bar fills.
  - *Too flustered* — Fluster must fall to 20 or less.
- **Calm water** is a band of river with no boats in it. Drifting there is safe.
- Each bump with another boat raises **Fluster**; heavier cargo raises it more. Reach the **river mouth** before Fluster reaches 100.
- Nothing moves until you press **Start** on the first-run How to play, and nothing moves while the Menu or a restart confirm is open.
- Stretches have names and sit in five reaches of twelve (Reed Shallows to Salt Estuary). A cleared stretch shows its calmest peak Fluster in the list. Reaching the mouth shows one lantern for each piece let go.
- Finish a stretch to open the next. After two losses on the same stretch a hint appears; the first hint is a question.
- Header: **Pause** (after a win it becomes **Next stretch**; after a loss, **Try again**) and **Menu**. Restart is in the menu and asks you to confirm first.
- Settings: pace (Normal or Slow), text size (100%, 125%, 150%) and reduce motion (stops the scrolling ripples and the bump pulse; the rules do not change).

## Content and difficulty

Sixty stretches are generated from their index (`scripts/stretches.gd`) and are the same every time. Calm water comes first, then traffic.

Stretches 1 to 5 are the opening. Their first boat comes 300 units after the calm water (empty river), and a bump costs 60% of full price, so a full-cargo bump adds 33.6 Fluster instead of 54. Stretch 6 uses full bump cost, so bumps step up at stretch 6. Not yet playtested.

Ramp measured by `tests/test_levels.gd` on Normal, averaged over each 12-stretch bucket. *Bumps* are the drifting policy's bumps. *Margin* is 100 minus the highest Fluster the drifter reached (higher is safer).

| Stretches | Drifter bumps (avg) | Drifter margin (avg) |
| --- | --- | --- |
| 1–12 | 0.08 | 99.5 |
| 13–24 | 0.17 | 98.9 |
| 25–36 | 0.33 | 98.4 |
| 37–48 | 0.42 | 97.9 |
| 49–60 | 1.75 | 95.1 |

The ramp rises overall: the last bucket has the most bumps and the lowest margin. The middle buckets rise slowly and the final bucket is the first to rise sharply, so the ramp is not yet smooth. This is a policy measurement, not a human difficulty curve.

## Twist evidence

For every stretch, on both Normal and Slow, `tests/test_levels.gd` checks:

- keep-everything (autopilot, never lets go) **loses**;
- constant steering (never leaves the controls alone) **loses**;
- letting go when calm, with all five pieces dropped, **wins**;
- the drifter's margin on Slow is never below Normal's, compared in whole Fluster points.

For the opening (stretches 1 to 5), `tests/test_levels.gd` also checks:

- keep-everything survives at least 60% of the river on stretches 1 to 3, on Normal and Slow, and still loses before the mouth. Measured: 65% on each of stretches 1 to 3 (Normal and Slow);
- no single bump adds more than 35 Fluster on stretches 1 to 5 for any scripted policy (a full-cargo bump is 33.6);
- stretch 1 keep-everything with frame steps of 1/60 s and 1/10 s both lose, and survival is within 10%: 64.9% and 65.0% on Normal, the same on Slow.

These use scripted policies in `tests/policy.gd`. They show the rules admit this play; they do not show that a person finds it.

## Verify

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
cd /Volumes/SANDISK-Data/mm-wt/empty-boat/games/empty-boat
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t; echo "exit $?"; done
```

Each test prints a summary line and exits 0 only when it has no failures. Screenshots (not headless, about two minutes):

```sh
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Last run for this build (all exit 0; the import step runs first):

- `test_rules`: 73 checks, 0 failures
- `test_progress`: 33 checks, 0 failures
- `test_scene`: 70 checks, 0 failures
- `test_copy`: 23 checks, 0 failures
- `test_contrast`: 14 checks, 0 failures
- `test_fold`: 254 checks, 0 failures
- `test_layout`: 310 checks, 0 failures
- `test_levels`: 2103 checks, 0 failures

## Files

- `scripts/` — rules (`river_rules.gd`), stretches (`stretches.gd`), board (`river_view.gd`), screen (`main.gd`), saves (`progress.gd`), palette and theme (`palette.gd`), copy and hints (`copy.gd`), UI helpers (`ui.gd`), safe area (`safe_area.gd`).
- `tests/` — the tests above, plus the shared kit files (`test_layout.gd`, `test_fold.gd`, `test_contrast.gd`, `capture_screens.gd`) and `policy.gd` (test-only policies).
- `docs/` — `game-qa-master-checklist.md` (status per item), `playtest.md` (not run), `store/` (draft listing), `screenshots/`.
- `tools/make_icon.py` — writes the app icon set (`icon.png`, `icon_bg.png`, `icon_fg.png`).
- `fonts/` — Fraunces variable font and its OFL licence.
- `export_presets.cfg` — Web playtest preset only.

## Credits

Fraunces by The Fraunces Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).

## Not validated

- Demand, search terms, competitors.
- Whether adults 40+ find the rule, enjoy it, or can read and tap it at real sizes.
- Anything about calm, stress, memory, health or wellbeing. The game makes no such claim.
- Device behaviour: launch time, safe area on a notch, touch feel. The Godot 4.7.2 iOS Simulator library is x86_64-only, so device checks are blocked.
- Store listing: English only, not reviewed by the account owner, no store screenshots.
