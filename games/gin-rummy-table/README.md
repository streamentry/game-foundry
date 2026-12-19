# Gin Rummy Table

Offline Godot 4.7.2 / GDScript Gin Rummy for one player against a simple computer opponent. Seeded hands, unlimited undo inside your own turn, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- 52 cards, 10 each, one upcard starts the discard pile, 31 in the stock. Odd hand numbers start with you, even numbers with the computer. A hand number always gives the same deal.
- Each turn: draw the stock top or the top discard, then discard one card. You may not discard the card you just took from the pile.
- Groups: a set is 3 or 4 cards of one rank; a run is 3 or more of one suit in a row. Aces are low (A-2-3 is a run, Q-K-A is not). Cards outside groups are deadwood: ace 1, 2-10 face value, J Q K 10. The best grouping is found for you.
- Knock when the 10 cards you keep carry 10 or fewer deadwood points. Zero deadwood is gin.
- Scoring: knock scores the difference when yours is lower. Gin scores 25 plus the other hand's deadwood (no layoffs against gin). If the defender ends equal or lower (after laying off cards onto your groups), that is an undercut: they score 25 plus the difference. First to 100 wins the game.
- The hand is a draw (no score) when the stock falls to two cards.
- House simplifications: no first-turn pass round, no "big gin", no box or line bonuses, layoffs are applied automatically.

## Computer opponent
`scripts/ai.gd`: takes the top discard only if it joins a group, discards the card that leaves the least deadwood, knocks at 4 or less early, 7 or less midway, 10 or less late, and always goes gin. It never reads your hand.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, ready, knock, gin, win, menu, help`.

## Tests
`bash tools/run_game_tests.sh games/gin-rummy-table`

## Icon
`icon.png` is a placeholder drawn for the engineering build. Replace it through the brand pipeline before any store submission.
