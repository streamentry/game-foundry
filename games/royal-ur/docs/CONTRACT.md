# Royal Game of Ur: Open Dice - build contract (launch-factory run 20270102-163152)

This file is the agreement between the agents that build this game. The rules engine and the screens are written by different agents from this text, not from a sibling game's code.

## Product

- Store name **Royal Game of Ur: Open Dice**. Slug `royal-ur`. Bundle and package `com.streamentry.royalur`. Version 1.0.0, build 1. Godot 4.7.2, GDScript, portrait phone first, tablet supported.
- Queue rank 125 (`docs/portfolio/top-250.csv`). **Demand not validated. Age fit not validated.**
- Free, no ads, no purchases, no coins, no account, no online play. Plays fully offline. Only the factory telemetry.
- One person against the computer, or two people on one phone. Resume at any point.

## Brief (read 2027-01-02, Apple's public search, lookup and review feeds, US storefront)

- **User:** an adult 40+ who likes old board games and history, or met the Game of Ur in a museum or a video, and wants to play it on a phone. Age fit: unknown.
- **Job:** play a full game against a computer, or a friend at the same table, and trust the dice.
- **Search phrase:** "royal game of ur".
- **Rivals:**
  - Royal Game of Ur (AG), 453 ratings, 4.59, updated 2024-01-15, https://apps.apple.com/us/app/royal-game-of-ur-ag/id1455653921
  - Ancient Games (same maker, Ur inside), 290 ratings, 4.61, updated 2024-01-08, https://apps.apple.com/us/app/ancient-games/id1589948658
  - The Game of Royal Ur, 21 ratings, 4.90, updated 2026-12-01, https://apps.apple.com/us/app/the-game-of-royal-ur/id6757752391
  - 20 Squares: Royal Game of Ur, 17 ratings, 4.00, $0.99, updated 2025-09-16
  - UR: Game of Twenty Squares, 0 ratings, updated 2026-10-24
- **Recurring complaint:** distrust of the dice, then ads. In the newest 100 US reviews of the first app, 14 have three stars or fewer; several of them say the computer gets extra or lucky throws ("the computer controls the dice rolls", "the computer has unreasonably good luck"). In the newest 50 of Ancient Games, 12 have three stars or fewer, with "rigged" and "non-random throws" among them, and ads after every game. Dates 2020-10 to 2026-11. Small sample, one reading. Whether those dice are unfair is unknown and we never say so.
- **Our measurable advantage (hypothesis until compared in play):**
  1. **Throw your own dice.** Any side, the computer's too, can be thrown by hand with four coins at the table; you tap the number. The app then cannot influence a single throw.
  2. **App dice you can check.** All throws of a game follow from one number chosen before the first move. A short code of that number is on screen from the first throw. After the game the number is shown, with every throw listed, and anyone can recompute both.
  3. **Every throw counted.** A record per side of how often each total 0 to 4 came up, next to what four two-sided dice give on average (1, 4, 6, 4, 1 in 16).
  4. **See the danger before you move:** the exact chance in 16 that the piece is hit on the next throw.
  5. No ads, no coins, no account, every rule switch free.
  Never write "provably fair", "certified" or "guaranteed".
- **Where we lose:** no online play, no other ancient games, one board design.
- **Stop condition:** under 30 installs after 60 days, or a store calls it repetitive: no further work.

## Rules (the common modern reconstruction, after Irving Finkel)

- Two sides, 7 pieces each (switch: 5 for a shorter game). Four two-sided dice; the throw is how many show a marked tip: 0, 1, 2, 3 or 4, with chances 1, 4, 6, 4, 1 in 16.
- Each side's path has positions 1..14, then off. Positions 1-4 are that side's own squares, 5-12 are the shared middle row, 13-14 are own squares again. 0 = waiting, 15 = borne off.
- A move takes one piece forward by exactly the throw. A waiting piece enters to the position equal to the throw. Bearing off needs the exact throw (position + throw == 15).
- No landing on an own piece. Landing on an opponent on a shared square sends that piece back to waiting.
- Rosettes at positions 4, 8 and 14: landing there gives another throw.
- The middle rosette (position 8) is safe: a piece there cannot be captured, so the opponent cannot land on it (switch "Middle rosette is safe", on by default).
- A throw of 0, or no legal move, passes the turn. If any move is legal, one must be made.
- The first side with all pieces off wins.

## App dice (must be exactly true in code and tested)

- `Dice.throw_at(seed: int, index: int) -> int` is pure: SHA-256 of the ASCII text `ur:<seed>:<index>` (decimal, index from 0); the throw is the number of set bits among the four lowest bits of the first byte of the digest. This gives 1,4,6,4,1 in 16.
- `Dice.code(seed) -> String` is the first 8 hex characters (lowercase) of SHA-256 of `ur-seed:<seed>`.
- The seed is a non-negative integer below 2^53 drawn from `Crypto.generate_random_bytes` when a game starts. Nothing else feeds it. The seed and code are saved before the first throw is shown.
- Throws are consumed in order by whoever is to throw. The computer player is handed only a view of the board and the current throw; it never receives the seed or a later throw (tested).
- In "my own dice" mode no seed is used for those throws; the ledger counts them under the same side, marked as hand-thrown.

## Engine API (owned by the rules agent; pure, no scene, no autoload)

Files in `games/royal-ur/scripts/`: `dice.gd`, `rules.gd`, `ai.gd`, `odds.gd`, `hint.gd`, `ledger.gd`. Tests in `games/royal-ur/tests/`: `test_rules.gd`, `test_dice.gd`, `test_ai.gd`, `test_odds.gd`, `test_ledger.gd`. Preload by path, no `class_name`.

Write the exact signatures as a `## API` doc comment at the top of `rules.gd` within the first twenty minutes, then keep them stable. Required shape:

- Sides are 0 and 1. State is a plain Dictionary of ints, arrays, bools and strings that survives JSON (so read ints back with `int()`): pieces per side (positions 0..15), `turn`, `throw` (-1 when a throw is due), `winner` (-1 while playing), `throw_index`, `options` (`pieces` 5 or 7, `safe_middle` bool), and a history of throws and moves for the end screen.
- `Rules.new_game(options, first_side) -> Dictionary`.
- `Rules.set_throw(state, value) -> {state, events}` (refuses a second throw while one is pending; a throw with no legal move passes the turn and says so in events).
- `Rules.legal_moves(state) -> Array` of `{from, to}` path positions for the side to move (waiting pieces collapse to one move with from 0).
- `Rules.move(state, from) -> {state, events, error}`: events name entering, moving, capture, rosette (again), borne off, turn passed, win. An illegal move is refused with an error code and changes nothing.
- `Rules.is_valid(state) -> bool` for loading a save (rejects impossible boards: two own pieces on one square, shared-square clash, wrong piece count, values out of range).
- `Odds.hit_chance(state_after_move, side, pos) -> int` sixteenths that the opponent's next throw lets them capture that piece (0 on own squares and on a safe middle rosette). `Odds.after(state, from) -> int` the same for the destination of a move, taking into account that a rosette landing means the mover throws again first (then still report the chance for the opponent's next turn).
- `AI.choose(view, level) -> int` (the `from` of a legal move). `view` is `Rules.view(state)` = board, turn, current throw, options; never the seed. Levels 0 "easy", 1 "steady", 2 "sharp". Sharp searches ahead over all five throws (expectimax, at least two plies) with an evaluation of progress, safety and rosettes, and answers within 400 ms on a slow phone (measure on the PC and stay under 100 ms). Levels must differ measurably: a test plays at least 2,000 games per pairing with seeded throws, and the stronger level wins more than half by a stated margin. Easy still takes an obvious win.
- `Hint.for_state(state) -> {from, reason_key, reason_args}` using the sharp player. Reason keys: `off` (bears off), `capture`, `rosette`, `escape` (args: before, after sixteenths), `safe` (lands where it cannot be hit), `forward` (moves along, nothing else provable). Each reason must be true; a test checks every kind against the state over many random positions. Never claim "best move".
- `Ledger`: saved data as a plain Dictionary: settings, the current game (state + seed + code + who throws how), throw counts per side (app and hand), games won and lost per computer level, completed games and distinct local days (for the review gate), and load/save to `user://ur.json` with a safe fallback to blank on any corrupt or hostile file (never crash; validate the saved game with `Rules.is_valid`, and for app-dice games check that the recorded throws equal `Dice.throw_at` for their indices and the code equals `Dice.code(seed)`).

Tests first. The rules tests play at least 100,000 random games to the end with invariants (every piece accounted for, no two own pieces on a square, every state has a legal move or passes, game ends) and compare against a second, independently written referee inside the test. The dice test checks the distribution over at least 200,000 throws and the published vectors. Tests print `... : N checks, 0 failed` style output and exit non-zero on failure; follow `games/chalk-sixty-six/tests/harness.gd` for the test runner shape (copy that file).

## Identity (owned by the screens agent; put the detail in DESIGN.md)

- **A board of lapis and shell on a dark table.** Twenty squares in the historical H shape, drawn in code: lapis blue fields, ivory shell inlay lines, carnelian red centres, eight-petal rosettes, eye and dot motifs of our own drawing. Pieces are flat discs: ivory with five dark dots, dark stone with five ivory dots (the two sides differ in tone and in a ring mark, never by colour alone). Dice are small tetrahedra, marked tips shown with a white point.
- Portrait board: three columns, eight rows. Middle column is shared positions 5 (bottom) to 12 (top). Left column is the person's own squares: positions 4,3,2,1 in the four bottom rows (4 lowest) and 14,13 in the two top rows (13 highest). Right column mirrors it for the other side. The two empty rows in each side column hold that side's waiting and borne-off pieces.
- Type: Piazzolla for titles and numbers, Source Sans 3 for text (both OFL, copy them from a sibling's `fonts/` folder with their OFL files).
- **Play-first screen:** board, a throw area with the four dice and the total in a large numeral, one status line, a Home button, and a round "?" button (44 px or more) in the header. No rule paragraphs on the play screen.
- **Moving takes two taps** so that a slip costs nothing: tapping a piece that can move shows a ghost on the destination, the chance of being hit ("hit next: 4 in 16" as sixteen dots, switchable in settings) and a short line; tapping the ghost or the piece again moves. There is no take-back after a move, because the next throw is already fixed; say so in the help.
- Signature moments: landing on a rosette opens its petals and says "throw again"; a capture flips the hit piece back to its waiting row.
- First launch opens straight into a game with a three-step coach that advances on the real actions (throw, choose a piece, confirm).
- **Home sheet:** new game (computer easy, steady, sharp, or two people), dice choice per side (app or my own coins), pieces 7 or 5, safe middle switch, settings, dice record, about the dice.
- **"?" sheet:** the rules in three short illustrated steps, a key of every mark, "Why?" for the last hint, and how to check the app dice (the exact formula).
- **End of game:** winner, the code and the number behind it, the list of throws, both sides' counts for this game, play again.
- Settings: sound, haptics, larger text, high contrast, reduce motion, language, show the hit chance, share anonymous usage statistics (with the kit's Privacy policy button).
- Do not copy `main.gd`, menu, help, sheet or layout code from any sibling game. Only the vendored kits (`addons`, `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `assets/sfx`) and the language loader `scripts/i18n.gd` may be copied. Earlier games were judged "one template" under Apple 4.3(a) for exactly this.
- Every press is ignored for 0.25 s after a screen or sheet changes (a double tap must not make a move).
- `layout_direction` of the board and dice stays left-to-right in Arabic and Hebrew.

## Languages

English plus 35: ar bg ca cs da de el es es_MX fi fr fr_CA he hi hr hu id it ja ko ms nb nl pl pt pt_BR ro ru sk sv th tr uk zh_Hans zh_Hant. **No Vietnamese.** All player-visible strings go through `tr()` with keys in `i18n/strings.csv` (`keys,en,...`). Until translations exist the CSV has only `keys,en`. Keep strings few and short. Where a device has no font for a language the game shows English and keeps the saved choice.

## Return notes and review

- The build has no local-notification bridge, so no reminder is sent and no reminder switch is shown. Do not add one.
- Review request through `scripts/foundry/review_bridge.gd` at the end-of-game screen after three completed games on three distinct local days; one attempt per version and per 120 days (the vendored `review_gate.gd` does this).

## Telemetry

The vendored client only. `first_open`, `session_start`, `session_end`, `active_day` come from the kit. Add a gameplay event only if the kit's allowlist already has it (for example a completed-game event); read `scripts/telemetry/telemetry.gd` and do not invent names or properties.
