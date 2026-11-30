# Screenshot review · 2026-11-30

Evidence for QA checklist U1, U5, A1, A2, X1 and Z4 on all 33 Godot games (build 8 of 1.0.1).
Reviewed by eye from the contact sheets in `docs/qa/screens/`, then at full size where a sheet
left any doubt.

## How the shots were made

- **Rendered shots** (`tools/store_catalog/qa_capture.gd`, sheets by `qa_sheets.py`): the real
  main scene rendered at 2x on the canvas each phone actually gets under the projects' stretch
  rule (base 414x896, `canvas_items` + `expand`): iPhone SE 375x667 → 504x896, iPhone 11
  414x896 → 414x896, iPhone 16 Pro Max 440x956 → 414x899. Shots: a board in play, the same
  in grayscale, launch at each size, Larger text, and a pseudo-locale where every UI string from
  `i18n/strings.csv` is 30% longer and marked with ‹ ›, with Larger text on.
- **Simulator shots** (`tools/store_catalog/sim_qa.sh`): each exported Xcode project built for the
  iOS Simulator, installed fresh on an iPhone 16 Pro (Dynamic Island, iOS 18.5), launched and
  captured after it settles. `sim_iphone16pro.jpg` marks the Dynamic Island band (top 59 pt) and
  the home-indicator band (bottom 34 pt) in red.

## Findings

| Check | Result | Notes |
|---|---|---|
| U1 safe area | Pass | On the iPhone 16 Pro simulator every game keeps the Dynamic Island band to background only; content starts below it and the scroll area ends above the home indicator. |
| U5 sizes | Pass | SE, iPhone 11 and Pro Max canvases, with and without Larger text: no clipped or overlapping text, boards inside the screen. The app is iPhone-only and portrait (`targeted_device_family=0`, orientation portrait), so iPad and landscape do not apply. |
| A1 style | Pass | Each game's palette, type and shapes match its DESIGN.md (every colour is a token: `a1_scan.py` 33/33). Found and fixed in this review: every build opened on Godot's default logo (engine boot splash and the iOS launch storyboard). Launch now shows the game's own background colour, verified on the simulator; fixed in build 8. |
| A2 board at a glance | Pass | In grayscale every cell state is still distinct by symbol, number or word (stars, ✕, dots, "fixed", "BLACK", "SHIP", 0/1 on Takuzu tokens, ok/✓ counts). |
| X1 never colour-only | Pass | Same grayscale sheet; grayscale removes hue entirely, a stricter test than colour-blind simulation. Errors and solved states are also stated in words on the status line. |
| Z4 pseudo-locale | Pass | Every visible UI string comes from the table (marked ‹ ›) and wraps inside the screen at 30% longer with Larger text; `tests/test_pseudo_locale.gd` checks the same geometry in every game. |

An early capture squeezed the canvas to 375 units, narrower than any phone gets, and showed
Kropki Pairs overflowing. At the real SE canvas (504 units) it fits; the automated test already
used the real rule. Rendered shots also show the scroll area ending at 80% height: that comes from
the desktop capture window's safe-area insets, not the game; the simulator shots fill the screen.

Not covered here: sound (S2), haptics (S3), crash rate on store vitals, and board timings with
players (G7). A6 (solve reward) and T3 (monkey test) have their own records.
