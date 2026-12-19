# Euchre Table

Offline Godot 4.7.2 / GDScript partnership euchre: you and a computer partner against two computer opponents. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## House rules
- Four players in two teams (you and Partner against West and East). 24 cards (9 to ace), five each; the next card is turned up. The deal rotates.
- Round one: starting left of the dealer, each player may order up (the turned card's suit becomes trump and the dealer picks it up, then discards) or pass.
- Round two: each player may name any other suit or pass. If all pass, the dealer must name a suit ("stick the dealer").
- The caller may go alone: the partner sits out and three play.
- Trump ranks right bower (jack of trump), left bower (the other jack of its colour, which counts as trump), A, K, Q, 10, 9. Follow suit; the left bower follows trump, not its printed suit.
- Callers take 3 or 4 tricks: 1 point. All 5: 2 points (4 if alone). Fewer than 3 (a euchre): 2 points to the others. First to 10 wins, or 5 in a short game.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch`, `call`, `mid`, `hand`, `win`, `help`, `last` (Last trick sheet), `ledger` (menu after four hands).

## Not doing
Online play, jokers or other house variants (no "farmer's hand", no "next" or "going under"), multiplayer, leaderboards or ads.

## Open validation
Age fit with players aged 40+, the AI's feel as a partner, real-device performance, and search demand are all unverified.
