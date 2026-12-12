# Solve response and next board · 2026-11-30

> **Historical (added 2026-12-12):** measured on the unmerged `feat/store-catalog-release` builds (QA round 3, 2026-11-30/12-01). Main's games have changed since; rerun the matching `tools/store_catalog/*_report.py` before relying on these numbers.

QA checklist H5 (the first win feels great: a distinct response within 100 ms) and H6 (a reason to tap Next: the next board is one tap away and visibly different). `tools/store_catalog/solve_capture.gd` solves board 1 of each game with its own Hint button on the real scene and keeps the frame before the solving move and 100 ms after it, the same pair for the ordinary move before it, the settled solved board, and the board after pressing the game's own Next button. `solve_report.py` measures the share of screen pixels that changed. H5 passes when the solve changes at least 2% of the screen within 100 ms, and the 100 ms frames (`docs/qa/screens/h5_solve_100ms.jpg`) were reviewed by eye: every game shows its solve burst over the board and its solved state. The move before is hint-driven and also redraws the hint text, so it is shown for scale, not as a baseline. H6 passes when Next exists after the win and its board differs from the solved one. Each game also plays its solve sound and haptic (`feedback.gd`); whether it feels great is for players (H-checks).

**H5: 33/33 games. H6: 33/33 games.**

| Game | Screen changed by the solve (100 ms) | By an ordinary move | H5 | Next board differs | H6 |
|---|---|---|---|---|---|
| akari-evening | 25.4% | 6.8% | yes | 31% | yes |
| battleship-harbor | 19.7% | 12.3% | yes | 9% | yes |
| bridge-isles | 11.8% | 5.6% | yes | 9% | yes |
| cage-hearth | 43.8% | 14.8% | yes | 36% | yes |
| futoshiki-terrace | 23.9% | 7.3% | yes | 9% | yes |
| good-eye | 8.8% | 0.1% | yes | 8% | yes |
| hidato-walk | 9.6% | 11.9% | yes | 11% | yes |
| hitori-grove | 38.3% | 21.4% | yes | 18% | yes |
| kakuro-compass | 10.8% | 3.2% | yes | 5% | yes |
| kropki-pairs | 40.2% | 18.5% | yes | 16% | yes |
| kuromasu-windows | 30.2% | 15.4% | yes | 20% | yes |
| loop-lantern | 16.2% | 18.5% | yes | 27% | yes |
| nonogram-canvas | 24.2% | 18.3% | yes | 26% | yes |
| number-pyramid | 29.9% | 14.9% | yes | 16% | yes |
| numberlink-paths | 5.3% | 8.2% | yes | 26% | yes |
| nurikabe-bay | 26.9% | 8.3% | yes | 24% | yes |
| odd-bloom | 23.8% | 9.9% | yes | 12% | yes |
| one-path | 19.7% | 2.3% | yes | 22% | yes |
| pipe-garden | 26.1% | 8.4% | yes | 24% | yes |
| quiet-camp | 6.3% | 9.4% | yes | 8% | yes |
| quiet-shot | 10.4% | 9.0% | yes | 4% | yes |
| renzoku-meadow | 35.8% | 18.2% | yes | 6% | yes |
| ripple-rooms | 6.2% | 15.4% | yes | 13% | yes |
| shikaku-garden | 8.5% | 1.7% | yes | 36% | yes |
| skyline-steps | 17.4% | 16.6% | yes | 10% | yes |
| sliding-tiles | 20.0% | 15.4% | yes | 8% | yes |
| star-atlas | 9.3% | 14.1% | yes | 20% | yes |
| takuzu-lab | 21.1% | 21.3% | yes | 47% | yes |
| thermometer-studio | 18.3% | 1.2% | yes | 24% | yes |
| vowel-garden | 24.2% | 20.8% | yes | 36% | yes |
| word-ladder-lane | 24.1% | 2.3% | yes | 18% | yes |
| word-search-shores | 6.2% | 1.6% | yes | 10% | yes |
| word-square-studio | 41.1% | 7.9% | yes | 41% | yes |
