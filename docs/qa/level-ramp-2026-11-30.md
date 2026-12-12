# Difficulty ramp and first new idea · 2026-11-30

> **Historical (added 2026-12-12):** measured on the unmerged `feat/store-catalog-release` builds (QA round 3, 2026-11-30/12-01). Main's games have changed since; rerun the matching `tools/store_catalog/*_report.py` before relying on these numbers.

QA checklist L4 (smooth difficulty ramp: no board much harder than the next five) and H4 (an "aha" in the first three boards). Each game's `tests/test_breathers.gd` prints its own documented effort score per board (solver steps, search nodes or a weighted clue count, described in its DESIGN.md § Level plan); `tests/test_level_plan.gd` prints the idea schedule. A board is a spike when its score is above max(1.25 x next, next + 1), where next is the hardest of the five boards after it; breathers dip below their neighbours by design and are allowed. Board sizes only grow, except where a game's plan uses a smaller breather board. Run by `tools/store_catalog/ramp_report.py`; each game's own tests assert the same rules.

**L4: 33/33 games without a spike. H4: 33/33 games introduce their first new idea on board 2 or 3.**

| Game | Boards | Spikes | Worst ratio to next five | L4 | First new idea (board) | H4 |
|---|---|---|---|---|---|---|
| akari-evening | 100 | 0 | 1.06 | yes | 2 | yes |
| battleship-harbor | 150 | 0 | 1.00 | yes | 2 | yes |
| bridge-isles | 180 | 0 | 1.24 | yes | 2 | yes |
| cage-hearth | 130 | 0 | 1.02 | yes | 2 | yes |
| futoshiki-terrace | 100 | 0 | 1.00 | yes | 2 | yes |
| good-eye | 200 | 0 | 1.00 | yes | 2 | yes |
| hidato-walk | 130 | 0 | 1.23 | yes | 2 | yes |
| hitori-grove | 84 | 0 | 1.04 | yes | 2 | yes |
| kakuro-compass | 120 | 0 | 1.20 | yes | 2 | yes |
| kropki-pairs | 120 | 0 | 0.99 | yes | 2 | yes |
| kuromasu-windows | 110 | 0 | 1.24 | yes | 2 | yes |
| loop-lantern | 100 | 0 | 1.25 | yes | 2 | yes |
| nonogram-canvas | 130 | 0 | 1.02 | yes | 2 | yes |
| number-pyramid | 200 | 0 | 1.20 | yes | 2 | yes |
| numberlink-paths | 110 | 0 | 1.24 | yes | 2 | yes |
| nurikabe-bay | 100 | 0 | 1.21 | yes | 2 | yes |
| odd-bloom | 200 | 0 | 1.09 | yes | 2 | yes |
| one-path | 190 | 0 | 1.07 | yes | 2 | yes |
| pipe-garden | 100 | 0 | 1.00 | yes | 2 | yes |
| quiet-camp | 110 | 0 | 1.00 | yes | 2 | yes |
| quiet-shot | 200 | 0 | 1.25 | yes | 3 | yes |
| renzoku-meadow | 120 | 0 | 1.00 | yes | 2 | yes |
| ripple-rooms | 100 | 0 | 1.22 | yes | 2 | yes |
| shikaku-garden | 100 | 0 | 1.11 | yes | 2 | yes |
| skyline-steps | 100 | 0 | 1.03 | yes | 2 | yes |
| sliding-tiles | 180 | 0 | 1.00 | yes | 2 | yes |
| star-atlas | 100 | 0 | 1.16 | yes | 2 | yes |
| takuzu-lab | 120 | 0 | 1.25 | yes | 2 | yes |
| thermometer-studio | 100 | 0 | 1.01 | yes | 3 | yes |
| vowel-garden | 120 | 0 | 1.18 | yes | 3 | yes |
| word-ladder-lane | 200 | 0 | 1.00 | yes | 2 | yes |
| word-search-shores | 180 | 0 | 1.25 | yes | 2 | yes |
| word-square-studio | 190 | 0 | 2.00 | yes | 3 | yes |
