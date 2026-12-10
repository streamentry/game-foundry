# Game improve run 20261210-1803 — Tangram Atelier

First improvement run for `games/tangram-atelier`. Proposal: `games/tangram-atelier/docs/improvements/ideas-20261210-1803.md` (not player-validated). Skills: gamedev:puzzle, gamedev:game-ui-ux, gamedev:game-feel, gamedev:godot-ui-control. Implementation by Haiku agents, one idea each; reviewed, captured and re-tested by the lead.

## Ideas

| # | Idea | Result |
|---|---|---|
| 1 | **Turn back**: counter-clockwise 45° turn for the selected loose piece, in a piece row (Turn back · Flip) that appears only while a loose piece is selected | Shipped |
| 2 | **Two-step hint**: a second Hint press marks the tray piece that fits the outlined place (dashed gold ring + note); never moves, turns or places it | Shipped |
| 3 | **Next figure → next unmade**: the win card's primary key skips figures already made, wrapping; plain Next/Previous unchanged | Shipped |
| 4 | **Chapter silhouettes**: each Shapes/Things/Creatures row shows the figure's silhouette, faint (30 % ink) before it is made and solid ink after; text still says "made" | Shipped (faint alpha raised 0.18 → 0.3 after capture review) |
| 5 | **Event list in DESIGN.md** (E2) plus How to play copy for the new keys | Shipped |

Also: `qa_mode` gained `hint` and `turn` capture modes (not reachable in play). Version 1.2.0 (build 11), en-US release notes updated. Save format unchanged (no new keys); old saves load as before (`test_scene` resume and corrupt-save checks still pass).

## Files

Changed: `scripts/main.gd`, `scripts/board.gd`, `scripts/piece_view.gd`, `scripts/sheets.gd`, `scripts/palette.gd`, `DESIGN.md` (Events section), `README.md`, `docs/store/en-US.json` (release notes), `export_presets.cfg` and `project.godot` (1.2.0 / 11).
New: `tests/test_turn_back.gd`, `tests/test_hint_piece.gd`, `tests/test_next_unmade.gd`, `tests/test_chapter_thumbs.gd`, `docs/improvements/ideas-20261210-1803.md`. No shared kit or template touched.

## Tests (run 2026-12-10 from `games/tangram-atelier`, Godot 4.7.2, sandbox off so `user://` is writable)

`$G --headless --import` rc=0, then the `for t in tests/test_*.gd` loop: all 10 files rc=0, no SCRIPT ERROR / Parse Error / FAIL lines (run twice, after the alpha change too).

test_chapter_thumbs 8 checks · test_contrast 3 · test_hint_piece 23 · test_next_unmade 10 · test_rules 540 · test_safe_area 7 · test_scene 27 · test_text_size 5 (234 controls) · test_turn_back 17 · test_ui_sweep 28 (3,000 taps). All 0 failures.

`python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

Captures (`tools/qa_shot.gd`, isolated HOME, not committed): `hint` at 414×896 (ring on the parallelogram, outline on the card, note line), `turn` at 375×667 (piece row sits below the fold and is reached by the page scroll), `chapter` at 414×896 (silhouettes left of the names, no overlap), all looked at by eye.

## Checklist rows moved (headless evidence only)

G8 hints: one-step → graduated two-step, never solves (`test_hint_piece`). U5/X1: no seven-tap detour to undo an over-turn (`test_turn_back`). P2/P3: the finish leads to the next unmade figure (`test_next_unmade`). A6/P4: the chapter list fills in with inked silhouettes (`test_chapter_thumbs`); A2 kept (text "made" stays). E2: event table in `DESIGN.md`.

## Not verified

Device runs, iOS simulator, VoiceOver/TalkBack, players aged 40+, store review: **not run**. Localized What's New for 1.2.0 is English only in `en-US.json`; the 48 `docs/store/i18n/*.json` release notes still describe 1.1.0 and were not regenerated this run. Store screenshots were not regenerated.

## Next suggested idea

On the piece row, show the selected piece's name ("Parallelogram, turned 45°") as visible text so the state is readable without VoiceOver; and a gentle "figures made" count on the header caption.

## Store result (after merge of #362, commit 9967d7d0)

- Built from 9967d7d0 with `build_all.sh tangram-atelier`: signed AAB and IPA, both exports rc=0; IPA Info.plist reads 1.2.0 (11).
- **iOS:** `upload_ios.sh` UPLOAD SUCCEEDED for build 11. Version 1.1.0 (10) is still WAITING_FOR_REVIEW, so per the runbook the pending review was not withdrawn and 1.2.0 was **not submitted**; build 11 is ready to attach and submit once 1.1.0 clears. Uploaded is not released.
- **Android:** `play_publish.py --status completed --version-code 11 --release-name 1.2.0` committed AAB 11 to production (English release notes). It goes to Google review together with the first release; not approved or live yet.
- Store screenshots were not regenerated; the listing still shows 1.1.0 captures from the real build.
