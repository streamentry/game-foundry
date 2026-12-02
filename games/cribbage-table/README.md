# Cribbage Table

Independent offline Godot 4.7.2 / GDScript engineering playtest. Original UI, no network, account, ads, payments, gambling, publishing or production approval.

## Play
Two-player six-card cribbage against a local computer. Race to 121. Choose two cards for the crib, then reveal the starter. Peg by playing cards without exceeding 31; scores include fifteens, 31, pairs, triples, quads, runs, Go/last card. The non-dealer leads. When pegging ends, count non-dealer hand, dealer hand, then crib. Show scoring includes fifteens, runs, pairs, flush and nobs; a jack starter gives dealer two. The dealer alternates. Points and explanations are visible, no timer.

## Presentation
- `scripts/main.gd` owns state, the coach line (in the narration row), and the counting show; `scripts/table.gd` lays out cards and the count disc; `scripts/sheets.gd` draws the menu and match-won sheets; `scripts/rules.gd` is the unchanged rules engine.
- `scripts/board.gd` draws the maple peg board (two tracks, 121 holes in serpentine bands); pegs glide and hop, visual only.
- `scripts/count_lines.gd` splits each hand's total into named lines (fifteens, pairs, runs, flush, nobs) for the one-line-at-a-time show. Lines always sum to `rules.gd`.
- `scripts/kit/` is vendored (card faces, motion, feedback, display, safe area, skin). Fonts: Lora and Nunito (OFL, see `fonts/`).
- `scripts/advice.gd` suggests a pegging card for the Practice hints switch (pure, tested).
- Menu: table record line, Reduce motion, Four-colour suits, Practice hints, Sound, Vibration, Larger text, High contrast, How to play, New game, Replay tips.
- QA states: `tools/qa_shot.gd` modes `launch`, `mid`, `show`, `win`, `menu`.

Known deviations from DESIGN.md: the computer's play is applied to state immediately, but its card stays face down for 0.6 s (instant with Reduce motion) and input is never blocked on that delay; the show uses the same 1.2 s per line timing but reveals all lines at once with Reduce motion on.

## Run
```bash
godot --headless --path games/cribbage-table --editor --import --quit
godot --headless --path games/cribbage-table --script res://tests/test_rules.gd
godot --headless --path games/cribbage-table --script res://tests/test_scene.gd
godot --headless --path games/cribbage-table --script res://tests/test_journey.gd
godot --headless --path games/cribbage-table --script res://tests/test_matches.gd
godot --path games/cribbage-table
```

## Variant and validation limits
The computer chooses discards by scoring its remaining four cards over all possible starters outside its own initial hand, and pegging by immediate points; it does not use your hidden hand. The session saves scores, dealer, the table record and the hand in progress (discard or pegging), so relaunching resumes the same hand; a damaged or inconsistent saved hand is discarded and a fresh hand is dealt. No multiplayer, muggins, skunk stats or tournament claims. Rule checks are provided but native/runtime verification is pending.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
