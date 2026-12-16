# Dominoes Table

Offline Godot 4.7.2 / GDScript dominoes for one player against a simple computer opponent. Seeded rounds, Draw (default) or Block mode, undo for your last move inside a round, hints that explain themselves. No network, account, ads, payments or gambling.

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

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, lead, block, out, win, menu, help`.

## Tests
`bash tools/run_game_tests.sh games/dominoes-table`

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are drawn by `tools/store_catalog/logo_designs.py` (two ivory tiles on slate green). This icon is live on the App Store (1.0.0); replace it only by owner decision.
