# Canasta Table

Offline Godot 4.7.2 / GDScript Canasta for one player against a simple computer opponent, in two games: classic two-handed Canasta and, from 1.1.0, Hand and Foot. Seeded hands, unlimited undo inside your own turn, hints that show the move and say why. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings). Bundle id `com.streamentry.canastatable`. Store states are in `store/release-status.csv`; see `DESIGN.md` for identity and the gates that still apply.

## Rules as built: classic Canasta
- Two 52-card decks and four jokers (108 cards). 15 cards each; one natural upcard (4 to ace) starts the discard pile. Odd hand numbers start with you, even numbers with the computer; a hand number always gives the same deal.
- Red 3s are laid aside automatically and replaced (100 each, 800 for all four; they count against a side with no melds). 3s cannot be melded; discard a black 3 to block the pile.
- Turn: draw one card from the stock, or take the discard pile; meld if you wish; discard one card.
- Groups: three or more cards of one rank, no sequences, at least two natural cards, at most three wild cards (2s and jokers). One group per rank; add more cards to it later. A canasta (7+) takes no more wild cards.
- Canasta bonus: natural 500, mixed 300. Going out needs a canasta and scores 100. Without a canasta you must keep two cards in hand before discarding.
- Opening minimum (first melds of a hand): 50, or 90 once your game score is 1500, 120 from 3000, 15 below zero. All cards laid that turn count; you cannot discard until you reach it (Undo takes the turn back).
- The pile: blocked by a black 3 or a wild card on top. Frozen by a wild card inside it or by having no melds: take it only with two natural cards matching the top card. Unfrozen, you may also use one natural plus one wild card, or add the top card to your own group of that rank. The whole pile joins your hand.
- Card values: joker 50, 2 and ace 20, 8 to king 10, 3 to 7 five. Cards left in hand count against you.
- The game is to 5,000 (ties play on); "One hand only" (menu) plays one hand and the higher score wins. When the stock runs out the hand goes on only if the next player has already opened and can take the pile; otherwise it ends with no going-out bonus. A draw that finds only red 3s also ends it.
- Taking the pile must leave a card to discard (or the right to go out); otherwise it is refused.
- House simplifications: no concealed-hand bonus, no melding black 3s to go out, no partner or three-hand variants.

## Rules as built: Hand and Foot
Two players, following the individual-play rules described at [Pagat](https://www.pagat.com/rummy/handfoot.html) (read 2026-12-25; there is no single standard), with these choices:
- Three 52-card decks and six jokers (162 cards). Each side gets 11 cards in hand and 11 face down: the foot.
- Turn: draw two cards, or take the top seven cards of the pile (all of them if there are fewer) with two natural cards from your hand that match its top card. A black 3 or a wild card on top blocks it. Meld if you wish; discard one.
- Groups and wild cards as in classic Canasta (at most three wild cards). Seven or more is a canasta: clean (no wild card) 500, dirty 300.
- Playing every card in your hand picks up the foot: at once when the last cards are melded, for your next turn when the last one is discarded.
- Going out needs the foot picked up, one clean and one dirty canasta. It scores 100.
- Opening minimum by round: 50, 90, 120, 150. Four rounds make a game and the higher total wins.
- Red 3s score 100 each, minus 100 each for a side with no melds. Cards left in hand and foot count against you.

`R.deal(number, scores, mode, round)` deals both games; a state carries `mode` and `feet`. Saves from 1.0.0 have neither and load as classic. Each game keeps its own unfinished game (`parked` in the save).

## Computer opponent and hints
`scripts/ai.gd`: takes the pile whenever legal (and, if it must still open, the melds reach the minimum), lays every meld it can (naturals onto groups, new groups, a pair plus one wild card, wild cards that finish a canasta), and discards the card it needs least (black 3s first, wild cards last, ranks you have melded avoided). In Hand and Foot it keeps its longest clean group free of wild cards until it has a clean canasta. `test_foot_rules.gd` swaps the seats of 120 deals and gets exactly swapped scores, so the shuffle and the play favour nobody. It never reads your hand. Hints use the same planner for you: draw hint (stock or pile, with the matching cards lit), then the next meld (the cards lifted for you) or the discard, each with one plain sentence shown under "Why?" in the "?" sheet.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, table, help, menu, out, win, foot_launch, foot_mid, foot, foot_ready, foot_help, foot_menu, foot_out`.

## Tests
`bash tools/run_game_tests.sh games/canasta-table`

## Icon
`icon.png`, `icon_fg.png` and `icon_bg.png` are placeholders drawn for the engineering build. Replace them through the brand pipeline before any store submission.
