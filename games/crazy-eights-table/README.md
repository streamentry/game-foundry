# Crazy Eights Table

Offline Godot 4.7.2 / GDScript Crazy Eights for one player against one to three simple computer players. Seeded deals, unlimited undo inside your own turn, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- 52 cards. Two players get 5 cards each, three or four players get 7. One card starts the pile (never an 8; the first non-8 from the stock is turned over). Hand 1 starts with you and the lead moves round the table. A hand number and player count always give the same deal.
- Play a card that matches the top card's suit or rank. An 8 is wild: play it any time, then name a suit (it also matches any 8). A card with a different rank sets the suit to its own.
- **Draw rule (choice, documented):** by default, with no match you draw from the stock until you can play. House rule "Draw one card, then pass" draws one card and, if it does not match, passes. **Draw by choice (menu, on by default since 1.1.0):** you may also draw when a card fits, to keep an 8 for example. In draw-until mode you still have to play once a card fits; with "Draw one card" you may play or pass after the draw. A draw by choice takes only from the stock and never reshuffles the pile. The computer never draws by choice.
- When the stock is empty the pile under its top card is shuffled (the same way for the same hand) and becomes the stock. If there is nothing to draw you pass.
- A hand ends when someone empties their hand, or when every player in a row passes with nothing left to draw (the table is blocked and the lowest hand wins: fewest points, then fewest cards, then the lowest seat).
- Scoring: everyone except the winner adds the points of their leftover cards: 8 is 50, J Q K and 10 are 10, ace is 1, other cards their number. The winner adds nothing. Lowest score is best. When anyone reaches 100 the match ends and the lowest total wins (ties go to the winner of the last hand). Menu option "One hand only": whoever goes out wins at once.
- **House rule "Action cards" (menu, off by default):** a 2 makes the next player draw two cards and miss their turn, a queen skips the next player, an ace reverses the direction of play (with one opponent an ace is a skip). A round arrow left of the stock shows the direction when it matters (three or more players). Drawing two refills the stock from the pile like any draw. The starter card has no effect, and going out on an action card ends the hand at once (nobody draws). The switch takes effect immediately; turning it off sets play back to clockwise.
- House simplifications: no stacking of 2s, no draw-five or jokers, no penalty for going out on an 8, no calling "last card".

## Computer players
`scripts/ai.gd`: plays a legal card, keeps its 8s for later unless an 8 is its last card or the only legal play, dumps the card with the most points (preferring cards of the suit it holds most), and names the suit it holds most after an 8. With action cards on it slightly prefers playing a 2, queen or ace. It draws until it can play. It never reads your hand and does not count cards. Names: "Computer" when alone, otherwise Ada, Ben and Eli.

## Undo and saving
Undo takes back each draw in your turn and the 8 you played while the suit picker is open. It ends when the turn passes. The game saves after every move (`user://crazy_eights_v1.json`) and resumes mid-turn, including an open suit picker. Saves are validated and a damaged one starts a fresh game.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, mid3, many, saveeight, suit, win, menu, help, actions, actionsmenu`.

## Tests
`bash tools/run_game_tests.sh games/crazy-eights-table`

## Icon
`icon.png` is a placeholder drawn for the engineering build (`icon_bg.png` and `icon_fg.png` are its adaptive layers). Replace it through the brand pipeline before any store submission.
