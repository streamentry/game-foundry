# Brief: A4 round 2 — one clear screen, not a form (QA checklist A4, A5)

A strict independent design review (2026-11-30) failed A4 in most games for the same reasons,
which come from the shared catalog layout, not from the boards:

1. **Rules said two or three times.** The rule paragraph under the headline is repeated by a
   status line under the board ("Every row/column uses 1–4; …", "Fill each empty square …") and
   again by a help line ("Tap a square, then …; there is no timer").
2. **Three equal-weight header lines**: "PUZZLE 1 OF N • name", "Chapter 1 of 10 · …",
   "10 more boards to the First Ten badge." all in the same size.
3. **A stack of identical buttons below the board** with no primary action: Undo, Erase,
   Restart, Hint, Previous, Next, Today's board all look the same.

Futoshiki Terrace and Good Eye passed: a header with character, one filled input row, no
repeated rules. Make your games read like that, one game at a time, in the worktree
`/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

Players are adults 40+ (primary band 50–64). Calm, crafted, confident; never cute, never
"senior". Read `AGENTS.md` § "Primary audience" and each game's `DESIGN.md` first.

## The moves (do all that apply to the game)

1. **Rules once.** The rule paragraph under the headline stays. The status line under the board
   must not restate the rules when there is nothing to report: show the progress count and/or a
   cell-specific note ("Any of 1 to 4 fits here."), and keep every error, clash and solved
   message exactly as it is. Usually this is the "neutral" return of `Rules.status()` or the
   status text in `main.gd`.
2. **Help line on board 1 only.** A static "how to tap" help line shows only on the first journey
   board (state level 0, not the daily board); hide it on every other board.
3. **Header: two lines, not three.** Keep the heading "PUZZLE 1 OF N • name". Merge the chapter
   line and the badge/next-goal line into one muted meta line, e.g.
   "Chapter 1 of 10 · Dawn Terrace  •  10 more boards to the First Ten badge." Keep both pieces
   of information. Simplest: put the merged text in `chapter_label` and hide `badge_label`
   (or the reverse). Text stays ≥ 16 px, so it may wrap.
4. **Control hierarchy.** Exactly one filled, primary group: the input pad (numbers, letters,
   tools) or, if the game has no pad, its main action. Undo / Erase / Restart / Hint become one
   compact row of secondary buttons: outline style (transparent or paper fill, 1–2 px border in
   an ink token, ink text). Previous / Next / Today's board / Practice become a quiet text-style
   navigation row (no fill, no border, ink-muted text, still ≥ 44 pt tall). Keep every button,
   its text, its callback and its node; only restyle and regroup. After a solve, the game's
   Next button may take the primary style (it is the next action) if the game already
   highlights it.
5. **Tone.** Replace a single "!" in UI strings with a full stop ("Found in %d tap.").

Your task lists each game's specific findings from the review; fix those too.

## Hard rules
- Touch only `games/<slug>/` for your games. No shared tools, templates or other games.
- **No git commands at all.** No subagents. No downloads, no font files (SystemFont only).
- **Never colour alone (A2, X1).** Keep every state readable in grayscale.
- **Every colour is a DESIGN.md token.** New colours go into the game's DESIGN.md token table
  with a name; `python3 tools/store_catalog/a1_scan.py <slug>` checks it.
- **Contrast:** text ≥ 4.5:1 (large ≥ 3:1), 7:1 in High contrast mode; `tests/test_contrast.gd`.
  Touch targets ≥ 44 pt. Text ≥ 16 px. Outline/text buttons need ink text, not muted, if
  muted fails contrast.
- **Copy:** UI text lives in `i18n/strings.csv` (English key = English text). If you change a
  visible string, change the `tr()` key in code and the CSV row together, and update any test
  that checks the exact old words or which label holds them (change only that expectation,
  never the test's meaning). `python3 tools/store_catalog/z4_scan.py <slug>` must stay clean.
- Keep game rules, levels, saves and accessibility names unchanged. Visual and copy only.
- Motion goes through `scripts/motion.gd` (do not edit it).
- Do not move or remove the Reduce motion / Sound / Vibration / Larger text / High contrast
  switches.

## Method per game
1. Read `DESIGN.md`, `scripts/main.gd` (layout in `_ready`/`_build`, `_button`, status and
   heading code) and `scripts/rules.gd` (`status`).
2. Make the moves. Update DESIGN.md (layout order, button styles, any new token).
3. Look at your result. From the worktree root:
   ```
   GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
   $GODOT --headless --path games/<slug> --editor --import --quit
   (cd games/<slug> && $GODOT --path . --windowed --resolution 200x200 --script /Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/tools/store_catalog/qa_capture.gd -- /Volumes/SSD/game-foundry-store/a4r2/<slug>)
   ```
   Open `/Volumes/SSD/game-foundry-store/a4r2/<slug>/se_play.png`, `se_gray.png` and
   `se_large.png` with the Read tool. Ask: is there one obvious primary group? Is any rule said
   twice? Iterate until yes / no.
4. Run every test and both scans:
   ```
   for t in games/<slug>/tests/test_*.gd; do $GODOT --headless --path games/<slug> --script res://tests/$(basename $t) > $SCRATCH/a4r2_<slug>.log 2>&1; echo "$(basename $t) rc=$? $(grep -c 'SCRIPT ERROR\|^ERROR:' $SCRATCH/a4r2_<slug>.log)"; done
   python3 tools/store_catalog/a1_scan.py <slug>; python3 tools/store_catalog/z4_scan.py <slug>
   ```
   (`SCRATCH` = `/private/tmp/claude-501/-Volumes-SANDISK-Data-game-foundry/6044a27f-67e5-4233-8e31-3707e3298442/scratchpad`.)
   Every test rc=0 with 0 error lines; both scans clean.

## Report back (short, per game)
- What you changed, in two or three sentences; which strings changed.
- Test and scan results. Anything you could not do.
