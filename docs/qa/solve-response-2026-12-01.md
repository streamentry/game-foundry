# Solve response and next board · 2026-12-01

> **Historical (added 2026-12-12):** measured on the unmerged `feat/store-catalog-release` builds (QA round 3, 2026-11-30/12-01). Main's games have changed since; rerun the matching `tools/store_catalog/*_report.py` before relying on these numbers.

QA checklist H5 (the first win feels great: a distinct response within 100 ms) and H6 (a reason to tap Next: the next board is one tap away and visibly different). `tools/store_catalog/solve_capture.gd` solves board 1 of each game with its own Hint button on the real scene and keeps the frame before the solving move and 100 ms after it, the same pair for the ordinary move before it, the settled solved board, and the board after pressing the game's own Next button. `solve_report.py` measures the share of screen pixels that changed. H5 passes when the solve changes at least 2% of the screen within 100 ms, and the 100 ms frames (`docs/qa/screens/h5_solve_100ms.jpg`) were reviewed by eye: every game shows its solve burst over the board and its solved state. The move before is hint-driven and also redraws the hint text, so it is shown for scale, not as a baseline. H6 passes when Next exists after the win and its board differs from the solved one. Each game also plays its solve sound and haptic (`feedback.gd`); whether it feels great is for players (H-checks).

**H5: 33/33 games. H6: 33/33 games.**

| Game | Screen changed by the solve (100 ms) | By an ordinary move | H5 | Next board differs | H6 |
|---|---|---|---|---|---|
| akari-evening | 26.9% | 9.1% | yes | 36% | yes |
| battleship-harbor | 21.4% | 8.4% | yes | 14% | yes |
| bridge-isles | 6.4% | 5.3% | yes | 11% | yes |
| cage-hearth | 20.5% | 9.3% | yes | 17% | yes |
| futoshiki-terrace | 31.0% | 19.8% | yes | 16% | yes |
| good-eye | 14.6% | 0.3% | yes | 14% | yes |
| hidato-walk | 13.3% | 7.6% | yes | 21% | yes |
| hitori-grove | 29.3% | 8.2% | yes | 15% | yes |
| kakuro-compass | 9.5% | 4.6% | yes | 5% | yes |
| kropki-pairs | 37.1% | 15.7% | yes | 8% | yes |
| kuromasu-windows | 27.7% | 9.4% | yes | 26% | yes |
| loop-lantern | 7.3% | 12.2% | yes | 14% | yes |
| nonogram-canvas | 16.7% | 9.3% | yes | 18% | yes |
| number-pyramid | 30.4% | 15.7% | yes | 18% | yes |
| numberlink-paths | 6.7% | 5.8% | yes | 19% | yes |
| nurikabe-bay | 28.3% | 5.8% | yes | 30% | yes |
| odd-bloom | 25.7% | 6.9% | yes | 9% | yes |
| one-path | 9.3% | 1.3% | yes | 16% | yes |
| pipe-garden | 26.8% | 7.0% | yes | 22% | yes |
| quiet-camp | 9.5% | 7.3% | yes | 16% | yes |
| quiet-shot | 14.2% | 13.8% | yes | 9% | yes |
| renzoku-meadow | 38.0% | 20.8% | yes | 18% | yes |
| ripple-rooms | 5.0% | 11.3% | yes | 28% | yes |
| shikaku-garden | 7.8% | 1.7% | yes | 28% | yes |
| skyline-steps | 17.5% | 12.7% | yes | 16% | yes |
| sliding-tiles | 21.6% | 8.3% | yes | 14% | yes |
| star-atlas | 6.7% | 5.7% | yes | 9% | yes |
| takuzu-lab | 22.5% | 12.1% | yes | 33% | yes |
| thermometer-studio | 15.0% | 1.3% | yes | 14% | yes |
| vowel-garden | 22.0% | 16.0% | yes | 28% | yes |
| word-ladder-lane | 22.6% | 0.5% | yes | 20% | yes |
| word-search-shores | 13.3% | 1.8% | yes | 17% | yes |
| word-square-studio | 39.1% | 9.0% | yes | 39% | yes |
