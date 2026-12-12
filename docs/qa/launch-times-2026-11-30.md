# Cold start to a playable board · 2026-11-30

> **Historical (added 2026-12-12):** measured on the unmerged `feat/store-catalog-release` builds (QA round 3, 2026-11-30/12-01). Main's games have changed since; rerun the matching `tools/store_catalog/*_report.py` before relying on these numbers.

QA checklist H1 (playing within 10 seconds of launch). Each game's release build, installed fresh on an iPhone 16 Pro simulator (iOS 18.5), launched once to warm up Rosetta's one-time translation, closed, and cold-started again by `tools/store_catalog/sim_launch_time.sh`, which screenshots every half second for 12 s. The time is the first frame from which the screen no longer changes (under 2% of pixels), i.e. the board is drawn and its intro has settled; measured from the launch command. Godot's simulator build is x86_64 under Rosetta on this Mac, slower than a phone, so these are upper bounds. A device stopwatch is still worth doing.

**33/33 games show the playable board within 10 s.** No game has a sign-up, consent screen or intro: the first screen is the board, and the first tap is a move.

| Game | Seconds to playable board | Within 10 s |
|---|---|---|
| akari-evening | 5.9 | yes |
| battleship-harbor | 5.7 | yes |
| bridge-isles | 5.2 | yes |
| cage-hearth | 6.0 | yes |
| futoshiki-terrace | 5.8 | yes |
| good-eye | 5.3 | yes |
| hidato-walk | 6.8 | yes |
| hitori-grove | 5.9 | yes |
| kakuro-compass | 6.5 | yes |
| kropki-pairs | 5.5 | yes |
| kuromasu-windows | 5.7 | yes |
| loop-lantern | 5.6 | yes |
| nonogram-canvas | 7.2 | yes |
| number-pyramid | 5.1 | yes |
| numberlink-paths | 5.8 | yes |
| nurikabe-bay | 5.4 | yes |
| odd-bloom | 5.5 | yes |
| one-path | 6.6 | yes |
| pipe-garden | 7.4 | yes |
| quiet-camp | 6.4 | yes |
| quiet-shot | 9.7 | yes |
| renzoku-meadow | 6.8 | yes |
| ripple-rooms | 6.0 | yes |
| shikaku-garden | 4.8 | yes |
| skyline-steps | 6.3 | yes |
| sliding-tiles | 6.0 | yes |
| star-atlas | 6.9 | yes |
| takuzu-lab | 5.5 | yes |
| thermometer-studio | 5.3 | yes |
| vowel-garden | 6.4 | yes |
| word-ladder-lane | 7.3 | yes |
| word-search-shores | 6.2 | yes |
| word-square-studio | 6.4 | yes |
