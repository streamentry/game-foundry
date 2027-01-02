# Region Digits

Suguru on marquetry panels. Godot 4.7.2, portrait, offline. Store name: **Region Digits: Suguru Puzzle**. Queue rank 24 (IR-118). Design: [DESIGN.md](DESIGN.md). Brief: [docs/brief.md](docs/brief.md).

**Demand not validated. Age fit not validated. No players have been watched. Not run on a phone.**

- Rules: a piece of N squares holds 1 to N, each once; equal digits never touch, not even at a corner.
- 180 panels in six drawers (5x5 to 7x8) and 366 daily ones in `data/boards.json`. `python3 tools/build_boards.py` makes them with `tools/make_boards.c`, where every panel must fall to named deductions alone, and counts the answers again with a separate brute-force search: exactly one each.
- `scripts/logic.gd` the deductions, `bench.gd` play and undo, `reasons.gd` the words for a hint, `save.gd` the file and backup, `panel_view.gd` the wood, `sheets.gd` shelf, rules and settings.
- Tests: `bash tools/run_game_tests.sh games/region-digits` from the repository root.
- Strings: `i18n/ui/*.json`, built by `python3 tools/i18n_build.py`. 36 languages; 35 are machine drafts, native review pending.
- Icons: `python3 tools/make_icons.py`, cut from a picture painted with an image model; its prompt is beside it in `store/assets/region-digits/concepts/`.
