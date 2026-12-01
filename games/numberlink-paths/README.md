# Numberlink Paths — standalone original Numberlink playtest

**Game Foundry prototype 18 · GF-014 · Godot 4.7.2**. An unvalidated engineering experiment, not a store release or an approved 45+ opportunity.

## How to play

Join every numbered pair of endpoints with one route of orthogonal steps. Routes never cross, branch, touch themselves or share squares, and together they cover the whole board.

**Controls:** choose a numbered pen chip (Pen 1 to Pen 5), then tap squares to paint them with that pen. Tapping a square painted with the same pen clears it. Numbered endpoints are fixed and cannot be painted over. Every pen chip and painted square shows its number as well as its colour.

**Boards:** 110 unique boards, all distinct under rotation, reflection and pair relabelling. The first 2 are the original 4×4 two-pair boards; then 4×4 boards with 3 pairs, 5×5 boards with 3 to 4 pairs, 6×6 boards with 3 and 5 pairs and 7×7 boards with 4 to 5 pairs. Each board has exactly one solution. Offline-only versioned saved progress (version 2; earlier unreleased saves are reset), Undo/Restart, no timer, ads, account, analytics, purchases or backend. A solved board unlocks the next board.

## Run and verify

Open `games/numberlink-paths/project.godot` in Godot 4.7.2 stable; press **F5**. Or execute:

```bash
godot --headless --path games/numberlink-paths --editor --import --quit
for t in games/numberlink-paths/tests/test_*.gd; do godot --headless --path games/numberlink-paths --script res://tests/$(basename $t); done
```
`test_rules` counts the solutions of every board with the game's own solver, `test_levels` checks the level set (count, names, no identical or symmetric copies), `test_progress` and `test_scene` cover saves and the pen palette, `test_motion` covers reduced motion and `test_safe_area` covers insets.
Regenerate the boards with `python3 tools/levelgen/numberlink-paths.py > games/numberlink-paths/scripts/level_factory.gd` (about two minutes).

**Correctness:** the generator proves every board has exactly one solution with an exhaustive route solver, and the game's own solver recounts each board in `test_rules`. UI smoke tests paint a full first-level solution through the pen palette; save tests reject malformed local state. This does **not** establish human difficulty calibration.

The [Numberlink Paths Web Playtest workflow](../../.github/workflows/numberlink-paths-preview.yml) exports one **downloadable** WebGL2 ZIP per successful run—not public hosting. Fully extract it, run `python3 serve.py`, then open **http://127.0.0.1:8000/** on that computer. Run `python3 serve.py --smoke` to verify assets load over HTTP. Direct `file://` opening may cause NetworkError. A hosted build can interpret `?level=4` challenge URLs; no public HTTPS deployment is included.

## Experimental gate

**Hypothesis:** Can numbered pen chips with large tap targets beat precise drag gestures for short play? **Opposition:** Full-board coverage with several pairs makes boards slower to fill than drawing lines, and tap painting may feel less tactile. Real-device legibility, VoiceOver/TalkBack, age-45+ preference, official Apple keyword popularity, acquisition, retention, payment and commercial viability remain **unmeasured**.

See the [standalone visual design](DESIGN.md), [research decision and stop condition](../../docs/research/game-experiments-18-to-22-2026-11-22.md), and [browser troubleshooting](../../docs/web-networkerror.md).
