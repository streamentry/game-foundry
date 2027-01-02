# Spare Buttons

Five in a line with sewing buttons on a square of linen. Godot 4.7.2, portrait, offline. Store name: **Spare Buttons: Color Lines**. Queue rank 141 (IR-565). Brief and design: [DESIGN.md](DESIGN.md).

**Demand not validated. Age fit not validated. No players have been watched. Not run on a phone.**

- Tray sizes 7×7 (five kinds), 8×8 (six), 9×9 (seven, only where squares stay 44 points), and a tray of the day.
- Rules in `scripts/tray.gd`, a turn on the saved game in `scripts/play.gd`, save and backup in `scripts/save.gd`, the hint in `scripts/hint.gd`.
- Tests: `bash tools/run_game_tests.sh games/spare-buttons` from the repository root.
- Strings: `i18n/ui/*.json`, built by `python3 tools/i18n_build.py`. 36 languages; 35 are machine drafts, native review pending.
- Icons are drawn by `tools/make_icons.py`.
