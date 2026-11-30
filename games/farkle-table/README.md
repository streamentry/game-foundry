# Farkle Table

Original Godot 4.7.2 offline engineering playtest. No ads, account, network or store release.

## Play
Roll six dice, tap scoring dice, then keep & roll or bank. Solo vs computer or local 2-player. First to 10,000 wins. Singles 1=100, 5=50; triples face×100 (ones=1000); 4/5/6 of a kind 2/3/4× triple; straight or three pairs 1500. Two triples score their sum. No score busts the turn; hot dice restore six. All selected dice must score.

## Run
```bash
godot --headless --path games/farkle-table --editor --import --quit
godot --headless --path games/farkle-table --script res://tests/test_rules.gd
godot --headless --path games/farkle-table --script res://tests/test_scene.gd
godot --path games/farkle-table
```

## Scope and validation
House rules disclosed; no tournament final-round or opening threshold. Computer uses highest-scoring subset and banks at 500 points or when few dice remain. Saves completed turns; an unfinished turn restarts on relaunch.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Device, age-40+ playtests, accessibility, distribution and retention are unverified; no production or release approval.
