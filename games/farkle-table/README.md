# Farkle Table — The Dice Room

A quiet offline dice table for one person or two local players. Six ivory pip dice on felt, clear scores and decisions. Choose a quick 3,000-point match or a classic 10,000-point match, and a careful, steady or bold computer opponent (Cora, Sam or Ben). The computer uses only its own rolls and public score; no biased dice or hidden player modeling.

Roll, select scoring dice, keep and roll or bank. After keeping, you can also bank before the next roll. All selected dice must score. Hot dice restore six. First to target wins immediately (house rules; no final-round response, opening threshold or tournament claim). Optional mathematical odds show the exact probability of a roll with no scoring subset, not expected winnings or a promise of success. Score guide and explanations are always available; odds default off. No money, purchases, wagers or rewards outside the game.

Local save includes the current dice, selection, points, turn, match settings and recent turn journal; leaving does not reroll a pending turn. New-match changes require confirmation when a game is in progress. Card art is six original SVG dice faces, not licensed external assets.

Structure: `scripts/main.gd` owns game flow, persistence and QA hooks; `scripts/table.gd` draws the table (persistent dice nodes from `scripts/kit/die_face.gd`, `tumble()` on each roll, coach strip for the first three actions, the computer's turn playback); `scripts/sheets.gd` draws the Menu sheet (Reduce motion, Sound, Vibration, Larger text, High contrast), the win card and the new-table confirmation; `scripts/palette.gd` holds shared tokens and copy. Rules are unchanged in `scripts/rules.gd`. The computer's turn is resolved first with the same rules, then played back in about 0.5 s steps (at most 3 s); "Finish their turn" skips to the end, and Reduce motion applies it at once. The save file (`user://playtest_v1.json`, version 1) gained optional fields (kept dice, turns, best turn, last five matches, coach step); older saves still load.

## Run
```bash
godot --headless --path games/farkle-table --editor --import --quit
godot --headless --path games/farkle-table --script res://tests/test_rules.gd
godot --headless --path games/farkle-table --script res://tests/test_scene.gd
tools/run_game_tests.sh games/farkle-table
godot --path games/farkle-table
```

Rules are a disclosed practice variant. Real-device, accessibility, visual quality, target-player preference, retention and organic acquisition remain unvalidated. No production release approval.
