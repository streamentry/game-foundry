# Acrostic Notes

Independent Godot 4.7.2 GDScript offline engineering playtest, no account, network, ads, payments or store release.

## Play
Read word clues and enter their answers to reveal letters of an original short passage on a note card. Punctuation and unlinked letters are shown from the start. Tap a clue card, type with the letter keyboard (Back, Undo, Clear, Check), and each answered letter settles into its linked note slot. Tapping a note letter selects its clue. Finished passages go to the Notebook, where they can be reread. Daily note selection and local resume; the first launch opens straight into play with a three-step coach strip.

Keyboard keys are 52 pt tall and laid out on a seven-column grid so they fit 375 pt wide. Presentation lives in `scripts/main.gd` (built once; `render()` updates it). Rules are unchanged in `scripts/rules.gd`. Fonts: Source Serif 4 and Figtree, both SIL OFL (see `fonts/`).

Known gap: note slots are 22 pt wide by 56 pt tall tap targets, below the 48 pt target floor on the width axis, so clue cards (full width) are the primary path; note taps are a secondary shortcut.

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
