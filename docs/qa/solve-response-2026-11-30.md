# Solve response and next board · 2026-11-30

QA checklist H5 (the first win feels great: a distinct response within 100 ms) and H6 (a reason to tap Next: the next board is one tap away and visibly different). `tools/store_catalog/solve_capture.gd` solves board 1 of each game with its own Hint button on the real scene and keeps the frame before the solving move and 100 ms after it, the same pair for the ordinary move before it, the settled solved board, and the board after pressing the game's own Next button. `solve_report.py` measures the share of screen pixels that changed. H5 passes when the solve changes at least 2% of the screen within 100 ms, and the 100 ms frames (`docs/qa/screens/h5_solve_100ms.jpg`) were reviewed by eye: every game shows its solve burst over the board and its solved state. The move before is hint-driven and also redraws the hint text, so it is shown for scale, not as a baseline. H6 passes when Next exists after the win and its board differs from the solved one. Each game also plays its solve sound and haptic (`feedback.gd`); whether it feels great is for players (H-checks).

**H5: 30/33 games. H6: 30/33 games.**

| Game | Screen changed by the solve (100 ms) | By an ordinary move | H5 | Next board differs | H6 |
|---|---|---|---|---|---|
| akari-evening | 21.6% | 4.7% | yes | 29% | yes |
| battleship-harbor | 19.2% | 7.5% | yes | 8% | yes |
| bridge-isles | 3.6% | 2.3% | yes | 7% | yes |
| cage-hearth | 23.5% | 6.7% | yes | 21% | yes |
| futoshiki-terrace | 24.2% | 9.1% | yes | 9% | yes |
| good-eye | 5.1% | 0.0% | yes | 5% | yes |
| hidato-walk | — | — | no | — | no |
| hitori-grove | — | — | no | — | no |
| kakuro-compass | 9.5% | 5.7% | yes | 5% | yes |
| kropki-pairs | 25.7% | 4.4% | yes | 6% | yes |
| kuromasu-windows | 22.5% | 4.7% | yes | 19% | yes |
| loop-lantern | 3.8% | 8.2% | yes | 11% | yes |
| nonogram-canvas | 13.2% | 4.8% | yes | 13% | yes |
| number-pyramid | 20.1% | 7.8% | yes | 6% | yes |
| numberlink-paths | — | — | no | — | no |
| nurikabe-bay | 26.7% | 1.8% | yes | 23% | yes |
| odd-bloom | 23.7% | 6.3% | yes | 10% | yes |
| one-path | 7.2% | 1.7% | yes | 9% | yes |
| pipe-garden | 25.6% | 5.2% | yes | 21% | yes |
| quiet-camp | 6.7% | 3.5% | yes | 8% | yes |
| quiet-shot | 7.0% | 6.4% | yes | 3% | yes |
| renzoku-meadow | 29.1% | 3.1% | yes | 5% | yes |
| ripple-rooms | 7.5% | 5.0% | yes | 15% | yes |
| shikaku-garden | 8.8% | 1.9% | yes | 27% | yes |
| skyline-steps | 8.9% | 4.6% | yes | 9% | yes |
| sliding-tiles | 20.0% | 4.9% | yes | 7% | yes |
| star-atlas | 5.8% | 4.3% | yes | 6% | yes |
| takuzu-lab | 19.3% | 10.2% | yes | 32% | yes |
| thermometer-studio | 14.3% | 1.4% | yes | 8% | yes |
| vowel-garden | 19.5% | 12.1% | yes | 18% | yes |
| word-ladder-lane | 17.7% | 0.5% | yes | 12% | yes |
| word-search-shores | 5.2% | 1.6% | yes | 8% | yes |
| word-square-studio | 31.8% | 3.4% | yes | 29% | yes |
