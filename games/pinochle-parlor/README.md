# Pinochle Parlor

Offline single-deck pinochle for Godot 4.7.2 / GDScript, live in the stores. Two games: four players in partnerships with bidding (since 1.1.0), and two players against the Parlor Host. No account, ads, payments or gambling.

## Four players (scripts/partners/)
You and a partner (opposite) against Left and Right. 48 cards, 12 each, nothing passed between partners.
- **Bidding** starts left of the dealer, in tens from 200. A seat that passes is out. If the other three pass without a bid, the dealer takes it for 200. The highest bidder names any suit as trump and leads.
- **Melds**: run 150, royal marriage 40, marriage 20, aces/kings/queens/jacks around 100/80/60/40, pinochle (Q spades, J diamonds) 40, trump nine 10. Doubles: run 1,500, arounds 1,000/800/600/400, pinochle 300.
- **Tricks**: follow suit and beat the best card if you can; with none of the suit, trump, and over-trump if you can. Of two equal cards the first wins. Ace 11, ten 10, king 4, queen 3, jack 2, nine 0, last trick 10: 250 a hand.
- **Score**: a side's melds count only if it wins a trick. A side that misses its bid loses the bid. The first side to 1,000 wins; if both arrive in the same hand, the bidders win.

`auction.gd` holds the rules as functions from one state to the next, `bot.gd` the computer seats and the hints, `room.gd` the screen and flow, `words.gd` every sentence, `help.gd` the "?" sheet, `meter.gd` the bid bar. The computer sees only its own hand, the bids and the cards played; `test_partner_bot` checks this by re-dealing every hidden card. Its bidding formula was fitted to 2,800 simulated hands (`tests/sim_partner_fit.gd`); `tests/sim_partner_games.gd` prints self-play figures.

The minimum of 200 and the game of 1,000 are choices: with a minimum of 250 the dealer was stuck in 60% of simulated hands.

## Two players
Two-player single-deck practice variant against a computer. A 48-card deck contains two copies of A, 10, K, Q, J, 9 in each suit. Deal 12 each, reveal trump from stock bottom. Score opening-hand melds once, then play 24 tricks. While stock remains, follow-suit is optional; winner draws first and leads next. After stock ends, follow suit and beat the lead if able; otherwise trump if possible. Trick values A=11,10=10,K=4,Q=3,J=2,9=0, last trick +10. Highest combined meld/trick points wins the deal.

## Presentation
Scoreboard plaques, a turned trump card and a baize trick area, with the hand of 12 cards in two rows of six. The computer's card shows its back for 0.6 s before it turns over (instant with Reduce motion). Legal cards are bright with a brass ring; an illegal tap shakes the card and says why. Melds are highlighted and must be scored once before the first card. Meld chips name their cards. Suggest offers one legal card with a reason; once the stock is empty a "Still out" line counts unseen aces, tens and trumps. Trick points float to the winner, and the deal summary shows the best meld and best deal. The deal in progress is saved, so relaunching resumes it. The rules are behind "?". Menu holds Reduce motion, Four-colour suits, Sound, Vibration, Larger text and High contrast. Design: [DESIGN.md](DESIGN.md).

## Run
```bash
godot --headless --path games/pinochle-parlor --editor --import --quit
godot --headless --path games/pinochle-parlor --script res://tests/test_rules.gd
godot --headless --path games/pinochle-parlor --script res://tests/test_scene.gd
godot --path games/pinochle-parlor
tools/run_game_tests.sh games/pinochle-parlor
```

## Variant and validation limits
The two-player game is a simplified practice variant: no mid-deal meld declarations, exchange of trump nine, or match persistence beyond completed-deal records. Opening meld categories: trump run 150, royal marriage 40, common marriage 20, arounds A/K/Q/J=100/80/60/40, pinochle 40, trump nine 10; count single/double melds linearly, reuse across categories, subtract run marriages to avoid double-counting within run/marriage. Computer uses visible legal-play heuristic only. No experienced pinochle player has reviewed either game yet.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
