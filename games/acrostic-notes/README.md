# Acrostic Notes

Independent Godot 4.7.2 GDScript offline engineering playtest, no account, network, ads, payments or store release.

## Play
Read word clues and enter their answers to reveal letters of an original short passage. Each clue displays numbered passage positions; punctuation and unlinked letters are given. Tap a clue, use the large letter keyboard, backspace, undo, then check. The answer letters fill the corresponding passage slots automatically. Daily selection and local resume.

## Run
```bash
godot --headless --path games/acrostic-notes --editor --import --quit
godot --headless --path games/acrostic-notes --script res://tests/test_rules.gd
godot --headless --path games/acrostic-notes --script res://tests/test_scene.gd
godot --path games/acrostic-notes
```

## Limits
12 original mini linked-quotation puzzles. This assisted mini format is inspired by acrostics; it does not encode a source/author in the first letters. Answer meanings are editorial, not a proof of linguistic uniqueness. All letter-position mappings are checked; full newspaper-length acrostics and native-language editing are pending.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Device QA, accessibility and age-40+ playtests, retention, distribution and economics unverified. Not production approval.
