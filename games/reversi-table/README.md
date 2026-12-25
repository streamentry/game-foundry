# Reversi Table

Reversi for a phone: an 8 x 8 walnut-and-felt table, bone and ink discs that flip with a soft click, and three computer neighbours (Iris, Marek and Odile) or a second person on the same phone. Offline, no ads, no account.

Release state: `publishing_status.json`. Age fit not validated.

## Rules (the documented variant)

- Four-disc start, passes allowed. Discs sit on d4, e4, d5 and e5 of an 8 x 8 board; Ink moves first and plays from the bottom.
- A legal move places one of your discs so that a run of the other side's discs lies between it and one of your discs in a straight line. Every such run is flipped.
- If the side to move has no legal move, it passes and the other side moves again. The game never skips a move silently: the status line says who passed. A player with a legal move cannot pass.
- The game ends when neither side can move. More discs wins; equal counts are a draw.

## Play

Tap a dotted square to place a disc. Trapped discs flip outward from it, and the computer's reply plays the same way. When a side has no move the status line says who passes. When the other side played several moves in a row, they are numbered and the reason stays on screen. **Again** replays that turn, **Undo** takes back your move and the reply, **Hint** rings a move and draws what it turns, and "?" gives the reason, the rules and a key to every mark.

The Menu has the opponent or two players (from the next game), finished games per opponent, legal-move marks, hint arrows, Reduce motion, sound, vibration, larger text, high contrast, the statistics switch, 37 languages and a backup as text. A game in progress is saved after every move; a damaged save keeps settings and records.

## Run and test

From the repository root:

```bash
tools/run_game_tests.sh games/reversi-table
```

Godot 4.7.2 is at `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. To open the project directly:

```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/reversi-table
```

All tests at once, each with its own save folder: `tests/run_parallel.sh`.

Icon art: `python3 art/make_icon.py` (numpy and Pillow), then `python3 tools/brand/brand_kit.py reversi-table` from the repository root.

## Layout

- `scripts/rules.gd`, `ai.gd`, `hint_reason.gd`: pure rules, computer opponents and the checkable reasons.
- `scripts/main.gd` flow and state, `board.gd` and `disc.gd` the board and its marks, `words.gd` what the screen says, `sheets.gd` and `help_sheet.gd` the pages, `save.gd` saved data and backup, `screen.gd` rebuild helpers, `qa_stage.gd` staged states.
- `scripts/i18n.gd`, `i18n/ui/*.json`, `tools/`: 37 languages. After editing: `python3 tools/i18n_extract.py`, `python3 tools/i18n_build.py`; after editing Chinese: `tools/make_cjk_fonts.py`.
- `scripts/nudges.gd`: reminder rules and lines, inert (see DESIGN.md).
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons/`: vendored. Do not edit here.
- `docs/store/`, `docs/web/en.json`, `publishing_status.json`: store text, web page, release state.

## Not checked

Any phone, tablet or simulator; VoiceOver and TalkBack; airplane mode on a device; players of any age; rivals (listings and reviews read, nothing installed); native review of 36 translations; a trademark search for the name.
