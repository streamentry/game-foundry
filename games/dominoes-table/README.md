# Dominoes Table

Offline Godot 4.7.2 / GDScript dominoes for one player against a simple computer opponent. Seeded rounds, Draw (default) or Block mode, undo for your last move inside a round, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- Double-six set, 28 tiles. 7 each; the other 14 are the boneyard. A round number and mode always give the same deal.
- Odd rounds you lead with any tile; even rounds the computer leads (its heaviest double, else its heaviest tile).
- The chain has two open ends. Play a tile that shows an open number. There is no spinner: a double leaves the same number open. If both ends show the same number, there is only one place to put a tile.
- Draw mode: with nothing to play you draw from the boneyard until a tile fits (you cannot draw while you can play). When the boneyard is empty you pass.
- Block mode: no drawing; with nothing to play you pass.
- A round ends when a player plays their last tile (they score the pips left in the other hand) or both players pass in a row (the lower hand scores the difference; equal hands score nothing).
- First to 100 wins the game. Scores and the round save after every move; undo takes back your last play, pass or draw (with the computer's reply) until the round ends.

## Computer opponent
`scripts/ai.gd`: plays a double while it holds more than three tiles, otherwise its heaviest tile, and breaks ties toward the end whose number it holds more of. It never reads your tiles.

## Languages
76 in-game languages: English plus 75 machine drafts, **native review pending** for every one. The game follows the device language (`scripts/i18n.gd` `best_match`, English when no table fits) and **Menu → Language** picks one by its own name; the choice saves as `lang`.
- Sources: `i18n/ui/<locale>.json` (English master `en.json`, 131 strings). After editing one, run `python3 tools/i18n_build.py` (checks keys, placeholders, line breaks and length, then writes `i18n/strings.csv` and the project's translation list) and `--import`. `*.translation` files are generated, not committed.
- Fonts: Lato and Source Serif 4 draw Latin, Greek and Cyrillic. Other scripts use the device's own fonts, attached explicitly (`I18n.attach_fallbacks`), with the regular face picked from collections. iOS gives Godot no readable Chinese font, so `fonts/NotoSans{SC,TC}-Dominoes.ttf` (Noto Sans SC/TC, SIL OFL, `fonts/OFL-NotoSansCJK.txt`) are bundled, cut to the characters the Chinese tables use. Rebuild them after editing `zh_Hans.json` or `zh_Hant.json`: `python3 tools/make_cjk_fonts.py --sc "NotoSansSC[wght].ttf" --tc "NotoSansTC[wght].ttf"` (needs fonttools; the sources are on github.com/google/fonts). If a language still cannot be drawn, the game shows English rather than blank text.
- Gate: `tests/test_locales.gd` checks every table for missing keys and placeholders, then switches to each language and checks the menu, mid-round, block, help and win screens at 375×667 and 414×896 with Larger text off and on: on screen, fits its box, 44 pt buttons, no English leaking through, a font for every letter, and names clear of scores.
- The game's title, "Dominoes Table", stays in English as on the store. Arabic, Persian, Urdu and Hebrew lay out right to left.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, lead, block, out, win, menu, help`.

## Tests
`bash tools/run_game_tests.sh games/dominoes-table`

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are drawn by `tools/store_catalog/logo_designs.py` (two ivory tiles on slate green). This icon is live on the App Store (1.0.0); replace it only by owner decision.
