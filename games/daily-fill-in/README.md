# Daily Fill-In — The Crossword Room

A quiet, tactile newspaper-style word-fit puzzle for adults. No trivia, ads, timers, accounts or backend. Godot 4.7.2.

## Play
24 four-word warm-ups, 46 classic six-word editions and 320 daily editions (one released per local day from 2026-12-01; generator `tools/levelgen/daily-fill-in.py`), all with unique bank-constrained solutions. Select an across/down slot and tap a word; shared letters must agree. The optional Fit filter narrows local possibilities. Hint identifies a constrained slot and explains its locally fitting words; it does not silently fill answers. If there is no full continuation, it advises undo/clear. No guesses counted against the player.

Today's paper is the daily edition for the local date; the Archive lists released papers only and resumes rather than erasing existing play. The library tracks completion across the pack and saves each in-progress board locally. Next advances to an unsolved puzzle; restart is undoable. Settings (Reduce motion, Sound, Vibration, Larger text, High contrast) persist. Daily content cycles after 320 days; difficulty is not calibrated. Presentation, motion and identity: see DESIGN.md.

## Run and verify
```bash
godot --headless --path games/daily-fill-in --editor --import --quit
godot --headless --path games/daily-fill-in --script res://tests/test_rules.gd
godot --headless --path games/daily-fill-in --script res://tests/test_scene.gd
godot --path games/daily-fill-in
```

[Market hypothesis](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). New build and real-device QA, font scaling, assistive tech, editorial difficulty and actual 40+ preference require verification. No production approval.
