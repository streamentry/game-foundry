# Every tap answers · 2026-12-01

> **Historical (added 2026-12-12):** measured on the unmerged `feat/store-catalog-release` builds (QA round 3, 2026-11-30/12-01). Main's games have changed since; rerun the matching `tools/store_catalog/*_report.py` before relying on these numbers.

QA checklist F1 (visible response within 100 ms on every input). `tools/store_catalog/tap_response.gd` loads each game's real main scene in a 414x896 window and taps every visible control that takes input (buttons and drawn boards) through Input, as a touch arrives on a device: it scrolls the control into view, lets the screen settle, films 100 ms without input (so an idle animation is never mistaken for an answer), then taps (down, up 50 ms later) and checks every frame drawn in the next 100 ms for changed pixels inside the control. Every button dips on finger-down and drawn boards show a touch ring where the finger landed (`scripts/motion.gd`), so a tap answers even when its effect shows elsewhere.

**33/33 games: every control answered. 763 of 763 controls in all.**

| Game | Controls tapped | Answered within 100 ms | Silent | Still animating without input | Pass |
|---|---|---|---|---|---|
| akari-evening | 30 | 30 | 0 | 0 | yes |
| battleship-harbor | 28 | 28 | 0 | 0 | yes |
| bridge-isles | 15 | 15 | 0 | 0 | yes |
| cage-hearth | 30 | 30 | 0 | 0 | yes |
| futoshiki-terrace | 28 | 28 | 0 | 0 | yes |
| good-eye | 14 | 14 | 0 | 0 | yes |
| hidato-walk | 16 | 16 | 0 | 0 | yes |
| hitori-grove | 25 | 25 | 0 | 0 | yes |
| kakuro-compass | 29 | 29 | 0 | 0 | yes |
| kropki-pairs | 28 | 28 | 0 | 0 | yes |
| kuromasu-windows | 18 | 18 | 0 | 0 | yes |
| loop-lantern | 14 | 14 | 0 | 0 | yes |
| nonogram-canvas | 34 | 34 | 0 | 0 | yes |
| number-pyramid | 21 | 21 | 0 | 0 | yes |
| numberlink-paths | 23 | 23 | 0 | 0 | yes |
| nurikabe-bay | 22 | 22 | 0 | 0 | yes |
| odd-bloom | 18 | 18 | 0 | 0 | yes |
| one-path | 14 | 14 | 0 | 0 | yes |
| pipe-garden | 18 | 18 | 0 | 0 | yes |
| quiet-camp | 31 | 31 | 0 | 0 | yes |
| quiet-shot | 14 | 14 | 0 | 0 | yes |
| renzoku-meadow | 29 | 29 | 0 | 0 | yes |
| ripple-rooms | 22 | 22 | 0 | 0 | yes |
| shikaku-garden | 24 | 24 | 0 | 0 | yes |
| skyline-steps | 30 | 30 | 0 | 0 | yes |
| sliding-tiles | 11 | 11 | 0 | 0 | yes |
| star-atlas | 34 | 34 | 0 | 0 | yes |
| takuzu-lab | 28 | 28 | 0 | 0 | yes |
| thermometer-studio | 25 | 25 | 0 | 0 | yes |
| vowel-garden | 19 | 19 | 0 | 0 | yes |
| word-ladder-lane | 14 | 14 | 0 | 0 | yes |
| word-search-shores | 45 | 45 | 0 | 0 | yes |
| word-square-studio | 12 | 12 | 0 | 0 | yes |
