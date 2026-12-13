# Word Square Studio — original independent symmetric word squares playtest

**Game Foundry prototype 25 · GF-038 · Godot 4.7.2**, purely a research implementation. No app-store production approval or business validation.

## Game

Arrange 3 or 4 common English words, each 3 or 4 letters long, so each vertical column matches the corresponding horizontal row. From level 12 some levels show an extra card that is not needed.

**Interaction:** Tap the unplaced word cards in top-to-bottom order; the board shows row positions immediately. **Content:** 190 original levels, generated and verified by `tools/levelgen/word-square-studio.py`: levels 1-81 are 3x3 squares (3 cards, with spare cards from level 5); levels 82-190 are 4x4 squares (4 cards, with up to two spare cards). The ideas arrive in order: one new idea per level, at least every 12 levels (`scripts/level_plan.gd`). Every level has exactly one symmetric square among all placements of its cards. Each original puzzle is playable on a standalone Godot project with offline saved progress, Undo, Restart, Next, a "?" help sheet with the rules and a Why? for the last hint, no timer, account, ads, payments or analytics SDK.

## Build and test locally

Open `games/word-square-studio/project.godot` in Godot 4.7.2 standard editor and press F5. For deterministic verification:

```bash
godot --headless --path games/word-square-studio --editor --import --quit
godot --headless --path games/word-square-studio --script res://tests/test_rules.gd
godot --headless --path games/word-square-studio --script res://tests/test_progress.gd
godot --headless --path games/word-square-studio --script res://tests/test_scene.gd
godot --headless --path games/word-square-studio --script res://tests/test_levels.gd
godot --headless --path games/word-square-studio --script res://tests/test_help_sheet.gd
godot --headless --path games/word-square-studio --script res://tests/test_text_budget.gd
godot --headless --path games/word-square-studio --script res://tests/test_solve_cue.gd
godot --headless --path games/word-square-studio --script res://tests/test_unlock_permanence.gd
```

The [Word Square Studio Web preview workflow](../../.github/workflows/word-square-studio-preview.yml) exports an independent single-threaded **downloadable** WebGL2 ZIP, bundled with an HTTP `serve.py` helper, not a public website. Download and extract the entire Actions artifact; from inside the extracted folder, run `python3 serve.py` and visit `http://127.0.0.1:8000/`. `python3 serve.py --smoke` verifies the assets. Opening `index.html` through `file://` can cause NetworkError.

## Research status and failure criterion

**Testable advantage:** Can a three-word symmetry puzzle create a fast satisfying first-play loop without word-definition hints? **Strongest criticism:** Levels 1-20 use three-word squares; 4x4 squares and decoy cards start at levels 21 and 12, but the curve is untested with players. These are small original puzzle fixtures and their scripted tests establish narrow rule/content correctness, **not** that actual players 45+ understand, enjoy or return, that the levels are difficulty-calibrated, or that non-branded App Store search demand exists. Test on physical phones and against direct mature incumbents before adding content.

See [independent visual direction](DESIGN.md), [ten-game research and explicit correctness caveats](../../docs/research/game-experiments-23-to-32-2026-11-22.md) and [browser/network troubleshooting](../../docs/web-networkerror.md).
