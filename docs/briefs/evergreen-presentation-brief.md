# Evergreen presentation brief (implementation agents)

**Goal:** turn one text-first playtest into a premium, distinctive, store-credible mobile game screen for adults 40+, without changing its rules. Reference implementation: `games/daily-fill-in/scripts/main.gd` (read it fully before starting — copy its *structure*, never its *look*).

Your game's identity (palette, type, board, motion, copy, ceremony) is specified in `games/<slug>/DESIGN.md`. Follow it exactly; where it is silent, choose what a top-10 store app in that genre would do, restrained and legible.

## Hard rules
1. **Scope:** edit only `games/<slug>/` (scripts, scenes, tests, fonts, README). Never edit `shared/`, `tools/`, other games, or git. Do not spawn sub-agents.
2. **Rules are frozen.** Do not change `scripts/rules.gd` behavior. Existing `tests/test_rules.gd` must keep passing unchanged. You may adapt `tests/test_scene.gd` only where it reaches into old UI internals; keep every behavioral check (solve/undo/save/resume/completion) and add checks, never remove coverage.
3. **Kit, vendored:** use `res://scripts/kit/{motion,feedback,display,safe_area,skin,card_face,die_face}.gd` (already copied in; do not edit them). Alias skin as `const Look = preload("res://scripts/kit/skin.gd")` (`Skin` collides with a Godot class). Never name a member `focus_mode`, `size`, `scale`, `name`, `position`, `visible`, `theme`.
4. **Replace `ui.gd`:** `main.gd` becomes `extends Control` and owns presentation; delete `scripts/ui.gd` (+ `.uid`). Keep the save file path and version-1 format (`user://playtest_v1.json`, `{"version":1,"state":{...}}`) and validate every loaded field (see `_load()` in the reference).
5. **Persistent nodes, not rebuilds.** Build the layout once; `render()` updates text/styles. Boards/cards/dice that animate must survive between moves (motion needs live nodes). Rebuild only when the puzzle/deal changes.
6. **Fonts:** two families max, from the DESIGN.md. Copy `.ttf` + OFL licence from the repo path given there into `games/<slug>/fonts/`. Variable fonts must pin weight with `Look.font(path, weight, axes)`.
7. **Layout:** `ScrollContainer` → `MarginContainer` (18 px sides) → `VBoxContainer page` (keep the `page` member: tests use it). `SafeArea.attach(scroll)`. The core loop (board + the primary actions) must be visible without scrolling at 414×896; 375×667 may scroll. No horizontal overflow at any size, Larger text on or off.
8. **Settings sheet** ("Menu"): a `CheckButton` named `ReduceMotionToggle` with text "Reduce motion", dressed with `Look.dress_switch(...)`, then call `Feedback.attach_toggles(self)` (adds Sound, Vibration, Larger text, High contrast). Also: How to play text, Restart/New game, Replay tips, "No ads, no account, no tracking. Plays offline." Call `Display.watch(self)` once in `_ready()` after building.
9. **First 30 seconds:** first launch (empty save) opens straight into play with a 3-step coach strip (persisted `coach` step) that advances on the real actions it teaches, plus "Got it". No splash, no menu wall.
10. **Feel:** every tap → `motion.press`; placements → `pop`; illegal → `shake` + plain-language reason; group/hand complete → `sweep`; win → ceremony (sweep + `celebrate` + a game-specific signature moment from DESIGN.md + summary card with a primary next action). `motion.owner = self`. Respect `reduced_motion` (persist it). Game state never waits on animation.
11. **Accessibility:** text ≥16 px everywhere (labels in buttons too); touch targets ≥48 px; WCAG contrast 4.5:1 (3:1 ≥24 px); never color-only state; every interactive control gets `accessibility_name` when its text is not self-explanatory; a visible focus ring (`Look.focus_ring`).
12. **QA hooks** on main: `qa_reset(seed:int)` (fresh deterministic state, coach done), `qa_play_moves(n:int)` (n real moves through the game's own methods), `qa_mode(mode:String)` with modes `mid`, `win` (or `solved`), `menu`, plus any game-specific mode DESIGN.md lists.
13. **Copy:** warm, adult, concise. No exclamation-mark spam, no casino/gambling language, no "Great job!!", no health/brain claims. Fix grammar bugs (e.g. "You's turn").

## Gates (all must pass before you report done)
```bash
tools/run_game_tests.sh games/<slug>          # must print N/N passed — includes contrast, 16px text, safe area, 3,000-tap UI sweep
S=$(mktemp -d); G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
for m in launch mid win menu; do HOME=$S/h_$m $G --path games/<slug> --script $PWD/tools/qa_shot.gd -- $S/$m.png $m; done
HOME=$S/h_se $G --path games/<slug> --script $PWD/tools/qa_shot.gd -- $S/se.png mid 667 375
```
Open every PNG with the Read tool and fix what looks wrong (clipping, overlap, unreadable text, empty areas, default-Godot look). Iterate until it looks like a premium store screenshot. Report: final test summary line, PNG paths, and a 5-line list of what changed. Do not claim device/age-fit validation.
