# Codeword Press

Independent Godot 4.7.2 GDScript offline engineering playtest, no account, network, ads, payments or store release.

## Play
Each numbered square represents a letter; the same number always uses the same letter. Assign a letter to all cells of a code. Two code clues are given. A four-word bank assists beginners; every displayed word must be used once. Undo, clear, a free hint (one code at a time), Check, restart, today's press in the menu, hardware-keyboard letters, local resume.

## Run
```bash
godot --headless --path games/codeword-press --editor --import --quit
godot --headless --path games/codeword-press --script res://tests/test_rules.gd
godot --headless --path games/codeword-press --script res://tests/test_scene.gd
godot --headless --path games/codeword-press --script res://tests/test_journey.gd
godot --path games/codeword-press
```

## Limits
16 original assisted cipher grids. Uniqueness is established only with the given bank and clues, not an open English dictionary. This is a mini codeword variant, not a large conventional crossword. Full-size grid and editorial difficulty remain future work.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Device QA, accessibility and age-40+ playtests, retention, distribution and economics unverified. Not production approval.
