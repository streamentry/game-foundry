# Solve response and next board · 2026-11-30

QA checklist H5 (the first win feels great: a distinct response within 100 ms) and H6 (a reason to tap Next: the next board is one tap away and visibly different). `tools/store_catalog/solve_capture.gd` solves board 1 of each game with its own Hint button on the real scene and keeps the frame before the solving move and 100 ms after it, the same pair for the ordinary move before it, the settled solved board, and the board after pressing the game's own Next button. `solve_report.py` measures the share of screen pixels that changed. H5 passes when the solve changes at least 2% of the screen within 100 ms, and the 100 ms frames (`docs/qa/screens/h5_solve_100ms.jpg`) were reviewed by eye: every game shows its solve burst over the board and its solved state. The move before is hint-driven and also redraws the hint text, so it is shown for scale, not as a baseline. H6 passes when Next exists after the win and its board differs from the solved one. Each game also plays its solve sound and haptic (`feedback.gd`); whether it feels great is for players (H-checks).

**H5: 33/33 games. H6: 33/33 games.**

| Game | Screen changed by the solve (100 ms) | By an ordinary move | H5 | Next board differs | H6 |
|---|---|---|---|---|---|
| akari-evening | 30.2% | 6.9% | yes | 31% | yes |
| battleship-harbor | 19.6% | 13.0% | yes | 9% | yes |
| bridge-isles | 11.8% | 5.6% | yes | 9% | yes |
| cage-hearth | 43.9% | 14.7% | yes | 35% | yes |
| futoshiki-terrace | 24.1% | 7.5% | yes | 9% | yes |
| good-eye | 8.8% | 0.1% | yes | 8% | yes |
| hidato-walk | 9.5% | 11.8% | yes | 11% | yes |
| hitori-grove | 23.3% | 24.2% | yes | 18% | yes |
| kakuro-compass | 10.6% | 3.2% | yes | 5% | yes |
| kropki-pairs | 39.9% | 18.5% | yes | 16% | yes |
| kuromasu-windows | 30.1% | 15.0% | yes | 20% | yes |
| loop-lantern | 16.0% | 18.1% | yes | 27% | yes |
| nonogram-canvas | 24.2% | 17.7% | yes | 26% | yes |
| number-pyramid | 29.9% | 14.9% | yes | 16% | yes |
| numberlink-paths | 5.3% | 8.2% | yes | 26% | yes |
| nurikabe-bay | 26.9% | 8.2% | yes | 24% | yes |
| odd-bloom | 23.9% | 9.9% | yes | 12% | yes |
| one-path | 19.8% | 2.2% | yes | 22% | yes |
| pipe-garden | 26.0% | 8.5% | yes | 24% | yes |
| quiet-camp | 6.3% | 9.4% | yes | 8% | yes |
| quiet-shot | 9.2% | 7.8% | yes | 5% | yes |
| renzoku-meadow | 35.8% | 18.2% | yes | 6% | yes |
| ripple-rooms | 16.6% | 15.4% | yes | 16% | yes |
| shikaku-garden | 8.5% | 1.7% | yes | 36% | yes |
| skyline-steps | 17.4% | 15.8% | yes | 10% | yes |
| sliding-tiles | 19.9% | 15.4% | yes | 7% | yes |
| star-atlas | 9.3% | 14.1% | yes | 20% | yes |
| takuzu-lab | 22.0% | 21.3% | yes | 47% | yes |
| thermometer-studio | 18.1% | 1.2% | yes | 24% | yes |
| vowel-garden | 24.2% | 20.8% | yes | 36% | yes |
| word-ladder-lane | 24.2% | 2.3% | yes | 18% | yes |
| word-search-shores | 6.2% | 1.6% | yes | 10% | yes |
| word-square-studio | 41.1% | 8.0% | yes | 41% | yes |
