# Game improve run 20261204-2210 · Numberlink Paths

Chosen because it had never been improved (alphabetical first among the never-improved Godot games). Proposal: `games/numberlink-paths/docs/improvements/ideas-20261204-2210.md` (not player-validated).

Implementation: five Haiku agents, one at a time, because every idea touches `scripts/main.gd`. Opus reviewed every diff and checked desktop captures at 414×896 (5×5 board midway, 7×7 board solved). No image generation was needed (no new art; the icon and store graphics are unchanged).

## Ideas

| # | Idea | Checklist | Result |
|---|---|---|---|
| 1 | Every route seals: the signature route-seal sweep now plays for pens 3–5 as well (before, `_route_states` and `_animate_change` hard-coded pens 1 and 2, so most boards never sealed their later routes). Glow is the pen colour 75 % toward white | F6, H5, A6 | Shipped (bug fix) |
| 2 | Tap a numbered endpoint to pick its pen (endpoints were disabled buttons, so the most natural first tap did nothing). Board, Undo history and save are untouched | F1, G1, U3, X2 | Shipped |
| 3 | Joined pairs: chip reads `Pen N ✓` and its accessibility name says "joined"; progress line adds "k of m pairs joined" | A2, X1, G1 | Shipped. Copy says "joined", never "correct" |
| 4 | First-board coach: three steps advanced by pen choice, a paint and the solve; Skip tips; `coach_done` saved in `user://settings.json`; hidden for players who already unlocked board 2 and on today's board | H1, H2, H3 | Shipped |
| 5 | Route bridges: same-pen neighbours are joined by a bar of the pen colour across the 4 px gap, drawn under the cells (`Rules.links`, `_draw_links`) | A4, A6, A2 | Shipped. Capture check: reads as stitched ribbons on 5×5 and 7×7 |

Also fixed: the en-US Play short description said "lettered pair" and the Apple keywords said "letters"; both now say numbered/numbers (Z2). The translated listings still carry machine drafts of the old short description (native review pending). Added `apple.release_notes` for 1.0.2 and bumped `export_presets.cfg` to 1.0.2 (9).

## Files changed

`games/numberlink-paths/`: `scripts/main.gd`, `scripts/rules.gd` (`joined_count`, `links`), new `scripts/coach.gd`, `i18n/strings.csv`, new tests `test_route_seal.gd`, `test_endpoint_pen.gd`, `test_joined.gd`, `test_coach.gd`, `test_links.gd`, `DESIGN.md`, `docs/store/en-US.json`, `export_presets.cfg`, `docs/improvements/ideas-20261204-2210.md`. No shared template touched.

Save compatibility: progress save format unchanged; `user://settings.json` gains `coach_done`, and old files (only `reduced_motion`) still load (`test_coach`).

## Tests

From `games/numberlink-paths/`, Godot 4.7.2:

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL|ERROR:" ...; done
```

Result after the final edit: import rc=0; all 27 files rc=0 with no SCRIPT ERROR / Parse Error / FAIL / ERROR: lines (baseline before the run: 22/22). `python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

## Checklist rows moved (source evidence only)

- F6 / H5: every route closure now animates (`test_route_seal`).
- F1: tapping an endpoint answers (`test_endpoint_pen`).
- A2 / X1: joined pairs marked by ✓ and bridges, not colour alone (`test_joined`, `test_links`, captures).
- H1 / H2: coach exists and advances on real actions (`test_coach`); first-time timing with players still Unknown.

## Not verified

Physical iPhone/Android devices, VoiceOver/TalkBack, players aged 40+, store review. Captures were desktop renders only. Store state at run start: iOS 1.0.0 (build 4) WAITING_FOR_REVIEW; Play version code 8 on production, status completed. The store release of 1.0.2 (9) is recorded separately after merge.

## Next suggested idea

Drag to paint: let a finger slide from an endpoint across squares to paint a route in one stroke, keeping single taps as the full alternative (X2 stays satisfied).

## Store update 1.0.2 (9), after merge of PR #305

Built from the merged tree (`games/numberlink-paths` identical to main at 31276793): `build_all.sh` android=0 ios=0.
- **Google Play:** AAB uploaded and production release committed with status completed (`play_publish.py`: versionCodes=[9]). Sent to Google review; not yet live.
- **iOS:** build 9 uploaded (altool: UPLOAD SUCCEEDED). Not submitted: 1.0.0 (build 4) is still WAITING_FOR_REVIEW, and withdrawing it would reset the queue (runbook step 2). Submit 1.0.2 with `asc_new_version.py` + `asc_submit.py` after 1.0.0 is approved.
- Play listing screenshots are from the earlier real build and do not show the ✓ chips, bridges or coach yet.
