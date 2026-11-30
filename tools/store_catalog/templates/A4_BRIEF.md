# Brief: make each game look like itself (QA checklist A4, A5)

QA check A4: "Distinctive, not template: hierarchy by scale, intentional spacing, depth or
texture, a point of view; would look real in a store screenshot." A5: "Adult, not senior:
mature and calm; no infantilizing visuals or aging stereotypes." An independent design review
failed A4 in 20 of 33 games. Your task lists each game's findings and the fix the reviewer
proposed. Make each game pass, one game at a time, in the worktree
`/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

The players are adults 40+ (primary band 50–64). Calm, crafted, confident; never cute,
never "senior". Read `AGENTS.md` § "Primary audience" and the game's `DESIGN.md` first.

## What good looks like (the two strongest screens in the catalog)
- **Kakuro Compass:** Georgia serif headline and clues, a navy board card with cream and gold
  cells, a "Compass" readout. Look at `games/kakuro-compass/scripts/main.gd`.
- **Thermometer Studio / Pipe Garden / Sliding Tiles:** the board is drawn as an object (glass
  tubes, copper pipes, a wood tray), not as a grid of labelled boxes.

## Hard rules
- Touch only `games/<slug>/` for your games. No shared tools, templates or other games.
- **No git commands at all.** No subagents. No downloads: fonts must be system fonts through a
  `SystemFont` with fallbacks (for example `["Georgia", "Noto Serif", "serif"]`,
  `["Avenir Next", "Roboto", "sans-serif"]`, `["Baskerville", "Noto Serif", "serif"]`). Never
  add a font file.
- **Never colour alone (A2, X1).** If you take a word off a cell ("SHIP", "BLACK", "fixed",
  "2 clue", "ok", "▣"), its state must still be clear in grayscale by **shape, weight, pattern
  or symbol** that you draw (a hull shape, a solid block, a heavier tile border, a dot). Keep
  the words in the cell's `accessibility_name` / `accessibility_description` for screen readers.
- **Every colour is a DESIGN.md token.** Add new colours to the game's DESIGN.md token table
  with a name and use the same hex in code (`tools/store_catalog/a1_scan.py <slug>` checks it).
- **Contrast:** text ≥ 4.5:1 (large ≥ 3:1), 7:1 in High contrast mode; `tests/test_contrast.gd`
  measures it on the real scene. Touch targets stay ≥ 44 pt. Text stays ≥ 16 px.
- **Copy:** UI text lives in `i18n/strings.csv` (English key = English text); if you change a
  visible string, change the `tr()` key in code and the CSV row together, and update any test
  that checks the old words. Plain words, no exclamation marks in new copy.
- Keep game rules, levels, saves and tests' meaning unchanged. Visual and copy changes only.
- Motion goes through `scripts/motion.gd` (do not edit it).

## Method per game
1. Read the game's `DESIGN.md`, `scripts/main.gd` (palette constants, cell/board drawing),
   any board script, and the reviewer's findings in your task.
2. Make the listed fixes. Prefer one strong move (the board drawn as the game's object, the
   icon palette on screen, a display face for the headline) over many small tweaks. Update the
   game's DESIGN.md (tokens, style direction, type) to match what you built.
3. Look at your result. From the worktree root:
   ```
   GODOT=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
   $GODOT --headless --path games/<slug> --editor --import --quit
   (cd games/<slug> && $GODOT --path . --windowed --resolution 200x200 --script /Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/tools/store_catalog/qa_capture.gd -- /Volumes/SSD/game-foundry-store/a4/<slug>)
   ```
   Then open `/Volumes/SSD/game-foundry-store/a4/<slug>/se_play.png`, `se_gray.png`,
   `x_launch.png` and `se_large.png` with the Read tool and judge them honestly against the
   reviewer's finding. Iterate until the screen has its own point of view and the grayscale
   shot still shows every cell state.
4. Run every test:
   ```
   for t in games/<slug>/tests/test_*.gd; do $GODOT --headless --path games/<slug> --script res://tests/$(basename $t) >/tmp/a4_<slug>.log 2>&1; echo "$(basename $t) rc=$? $(grep -c 'SCRIPT ERROR\|^ERROR:' /tmp/a4_<slug>.log)"; done
   python3 tools/store_catalog/a1_scan.py <slug>; python3 tools/store_catalog/z4_scan.py <slug>
   ```
   Every test rc=0 with 0 error lines; both scans clean.

## Report back (short, per game)
- What you changed (palette, type, board drawing, copy), in two or three sentences.
- How each removed text label is now shown without colour.
- Test results and scan results. Anything you could not do.
