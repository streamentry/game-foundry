# Game improve run 20261201-0403 — difficult-guest

**Game:** The Difficult Guest (`games/difficult-guest/`, MM-010). Chosen because it had no earlier game-improve run and is first alphabetically among the Godot games without one (kakuro-compass, good-eye, akari-evening, attention-span, battleship-harbor, bridge-isles, cage-hearth and cutting-room already had runs). It is a conversation game with three nights and 15 guests, not a level puzzle, so level-count rows keep their earlier interpretation.

**Status of evidence:** code, headless tests and one windowed render of the board pictures only. No device, simulator, adult 40+ playtest, VoiceOver/TalkBack or store check was run. The hidden rule is still not in How to play.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | The stall answers back: eased pointer glide and a still ending picture per outcome | **Shipped** | F4, F6, A6 (Unknown), H5 support |
| 2 | Night-end tally: one cup per visit, plus a calm tally sentence | **Shipped** | P2, A6, H6, X1 |
| 3 | "You said" echo of the last reply, saved with the run | **Shipped** | G8 support, U8, X3 |
| 4 | Middle hint at four early exits that points at the track | **Shipped** | G8, D4 |
| 5 | Night plan, design-only event list, duplicate-line test | **Shipped** | G6, L3, E2 |

Idea spec: `games/difficult-guest/docs/improvements/ideas-20261201-0403.md`.

## Review notes (lead)

- Idea 1: the agent's comment on `set_motion` said the pointer snaps with motion *on*; corrected. Moved the second reveal cup from 0.56 to 0.54 of the width so it clears the guest's body at 320 px, and shortened the steam wisps (11 px) so they stay below the track pointer row. A same-target `set_view` leaves a running glide alone (no mid-flight jump).
- Idea 2: sentence logic checked by hand for 0/1/many and clause joining; it uses only "opened up", "walked out", "left". Cups use existing palette colours; upturned and empty cups differ by shape.
- Idea 3: save version stays 2; `last_reply` is optional in `_clean_run` and `resume`, so older saves load (tested). The echo label sits between the speaker and the line, Small style (18 px at 100%); layout and fold audits stay green at 10 viewports and 150% text.
- Idea 4: hint copy contains none of the hidden-rule phrases (tested).
- Idea 5: the duplicate test found no repeated guest line, reply or ledger line, so no dialogue was changed. Lead wrote DESIGN.md sections (Motion and endings, Hints, Night plan, Events) and checked the night facts against the roster.
- Seen in the render but not changed (pre-existing): on the 80 px board the guest's head touches the openness track, and the track still shows at night end.

## Files changed

- `games/difficult-guest/scripts/feel.gd` (new), `stall_board.gd`, `guest_rules.gd`, `copy.gd`, `progress.gd`, `main.gd`.
- Tests: `tests/test_feel.gd`, `tests/test_plan.gd` (new); `test_rules.gd`, `test_progress.gd`, `test_scene.gd` (extended).
- `games/difficult-guest/DESIGN.md`, `README.md`, `docs/game-qa-master-checklist.md`, `docs/improvements/ideas-20261201-0403.md`; `docs/research/decision-log.md`.

## Test commands and results

From `games/difficult-guest/`:

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/dg-final/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL" /Volumes/SSD/game-foundry-builds/dg-final/$(basename $t).log; done
```

- Baseline (before changes): import rc=0; 7 files, all rc=0 (contrast 10, fold 190, guests 3,916, layout 340, progress 29, rules 74, scene 62 checks; 0 failures).
- Final: import rc=0; 9 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL lines. Checks: contrast 10, feel 26, fold 190, guests 3,916, layout 340, plan 43, progress 36, rules 135, scene 68 — all 0 failures.
- Windowed render of the five board pictures (temporary script, deleted): reviewed by eye, shapes distinct.
- No shared template touched; store copy unchanged, so `check_i18n.py` was not needed. Screenshots in `docs/screenshots/` were not regenerated (play captures show a mid-visit board, which only gained the pointer position change).

## Checklist rows moved (evidence)

- G6 pending → Pass (plan): DESIGN.md Night plan, `tests/test_plan.gd`.
- L3 Pass (ids only) → Pass with text: `tests/test_plan.gd`.
- F4 n/a → Pass: `tests/test_feel.gd`.
- F6 n/a → Pass (code review).
- A6 n/a → Unknown: pictures exist; needs a recording and players.
- E2 pending → Pass: DESIGN.md Events.
- G8 stays pending (three tiers now; spoiling untested with players). P2 stays Pass with new evidence.

## Not verified

- Device runs (iPhone, Android), the iOS simulator, VoiceOver/TalkBack: not run.
- Adult 40+ playtests: not run. Whether the glide or the middle hint makes the hidden rule too easy is the open question for `docs/playtest.md`.
- Store review and store builds: not run, not built.

## Next suggested idea

Give the board more height (or move the track above the board) so the guest's head no longer touches the openness track, then regenerate `docs/screenshots/`; and show the night-end tally cups in the Menu ledger so the journey is visible after the night screen is gone.
