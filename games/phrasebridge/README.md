# Phrasebridge: Word Chain

**Independent Godot 4.7.2 research playtest — not approved for store submission.**

Connect two endpoint words using three cards. Every adjacent pair must form a familiar compound or expression. Example: RAIN → BOW → TIE → BREAK → FAST makes rainbow, bow tie, tie-break and breakfast. Start at either end. Tap an empty space, then a card; tap a filled space to remove its card. Check only when all three are placed. Optional hints place one answer tile, Undo reverses placements, Clear retains check/hint counts. No timers, ads, account or network. Copy puzzle sends a complete unsolved text challenge to any chat; Copy result includes the challenge and check/hint counts without ordered answers. Recipient can solve without installing anything.

## Scope
21 original authored fixtures; the accepted directed editorial graphs have exactly one solution each. This does **not** prove semantic uniqueness in unrestricted English or expert difficulty. All phrases and distractors need independent US English editorial review before production. Daily uses UTC day modulo 21; it repeats after 21 days. Practice cycles the same fixtures; daily and practice slots/checks/hints are saved separately locally. Undo history is session-only. Clipboard behavior on physical devices and visual accessibility are unverified. The SVG is an original placeholder icon, not a reviewed production brand.

## Run
Open project.godot in Godot 4.7.2 standard and press F5.
```bash
python3 games/phrasebridge/tests/check_content.py
godot --headless --path games/phrasebridge --editor --import --quit
godot --headless --path games/phrasebridge --script res://tests/test_rules.gd
godot --headless --path games/phrasebridge --script res://tests/test_scene.gd
```
CI: [.github/workflows/phrasebridge-playtest.yml](../../.github/workflows/phrasebridge-playtest.yml). Future Web/mobile presets must explicitly include content/puzzles.json (non-resource file). No exports, submission, paid acquisition or account changes in this PR.

Read [DESIGN.md](DESIGN.md), [STORE.md](STORE.md), and [research and gate](../../docs/research/phrasebridge-opportunity-2026-12-02.md).
