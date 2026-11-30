# Daily Fill-In — The Crossword Room

A quiet, tactile newspaper-style word-fit puzzle for adults. No trivia, ads, timers, accounts or backend. Godot 4.7.2.

## Play
24 four-word pocket puzzles and 46 six-word full lattices, with unique bank-constrained solutions. Select an across/down slot and tap a word; shared letters must agree. The optional Fit filter narrows local possibilities. Hint identifies a constrained slot and explains its locally fitting words; it does not silently fill answers. If there is no full continuation, it advises undo/clear. No guesses counted against the player.

The Today button chooses a deterministic UTC-date full lattice; it resumes rather than erasing existing play. The library tracks completion across the pack and saves each in-progress board locally. Next advances to an unsolved puzzle; restart is undoable. A+ persists. Content is a fixed authored pack and repeats; no claim of unlimited daily content or calibrated difficulty.

## Run and verify
```bash
godot --headless --path games/daily-fill-in --editor --import --quit
godot --headless --path games/daily-fill-in --script res://tests/test_rules.gd
godot --headless --path games/daily-fill-in --script res://tests/test_scene.gd
godot --path games/daily-fill-in
```

[Market hypothesis](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). New build and real-device QA, font scaling, assistive tech, editorial difficulty and actual 40+ preference require verification. No production approval.
