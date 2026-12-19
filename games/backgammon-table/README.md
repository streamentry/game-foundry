# Backgammon Table

Offline Godot 4.7.2 / GDScript Backgammon for one player against a computer at three levels. Seeded dice, unlimited undo inside your own turn, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- 24 points, 15 checkers each. You move from point 24 down to point 1 (your home board is bottom right on screen); the computer moves the other way.
- Two dice, each moving one checker. Doubles give four moves. You must play as many dice as you can; if only one can be played it must be the larger.
- Landing on a lone enemy checker hits it to the bar; two or more enemy checkers block a point. A checker on the bar must enter first.
- Bear off once all 15 of your checkers are home: an exact die, or a larger die from your highest point.
- The first to bear off all 15 wins a single game. Gammon and backgammon scoring is off by default; "Gammon counts double" makes either worth 2. There is no doubling cube.
- The opening roll is one throw of two dice (ties throw again): the higher die plays first. A game number always opens the same way and rolls the same dice.
- House simplifications: moves are one die at a time; no tripling for backgammon; no Crawford or match play.

## Computer opponent
`scripts/ai.gd`: Easy plays a random legal step per die. Medium looks at every full way to play the roll and keeps the best by a hand-made score (pip lead, hits, made points, lone checkers by hit chance, bar, primes). Hard re-ranks Medium's best four by the average of the player's best reply over all 21 rolls, within a time budget (450 ms, 40 ms in headless tests). It does not see the dice before they are thrown.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, hint, bear, win, menu, help`.

## Tests
`bash tools/run_game_tests.sh games/backgammon-table`

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are placeholders drawn for the engineering build. Replace them through the brand pipeline before any store submission.
