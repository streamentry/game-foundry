# Cribbage Table

Independent offline Godot 4.7.2 / GDScript engineering playtest. Original UI, no network, account, ads, payments, gambling, publishing or production approval.

## Play
Two-player six-card cribbage against a local computer. Race to 121. Choose two cards for the crib, then reveal the starter. Peg by playing cards without exceeding 31; scores include fifteens, 31, pairs, triples, quads, runs, Go/last card. The non-dealer leads. When pegging ends, count non-dealer hand, dealer hand, then crib. Show scoring includes fifteens, runs, pairs, flush and nobs; a jack starter gives dealer two. The dealer alternates. Points and explanations are visible, no timer.

## Run
```bash
godot --headless --path games/cribbage-table --editor --import --quit
godot --headless --path games/cribbage-table --script res://tests/test_rules.gd
godot --headless --path games/cribbage-table --script res://tests/test_scene.gd
godot --path games/cribbage-table
```

## Variant and validation limits
The computer chooses discards by scoring its remaining four cards over all possible starters outside its own initial hand, and pegging by immediate points; it does not use your hidden hand. Session saves the completed round's score and next dealer only; relaunching mid-round restarts that round. No multiplayer, animation, muggins, skunk stats or tournament claims. Rule checks are provided but native/runtime verification is pending.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
