# Brief: in-game text in a string table (QA Z4) for one Godot game

Goal: every player-visible string of `games/<slug>/` comes from a string table, so the game can
be translated later without code changes, and the layout survives text 30% longer. No real
translations are added now — English only. Read first: `scripts/main.gd` (and any other script
that shows text: hints, chapters, rules messages), `tests/test_pseudo_locale.gd` (shared, already
in the game — do not edit it), and `tools/store_catalog/templates/shared_strings.csv`.

## How Godot translates here

- A `Label`/`Button` translates its `text` automatically when the text is a key in a loaded
  translation. So a **plain literal** like `_button("Undo", ...)` needs no code change — only a row
  in the table whose key is exactly `Undo`.
- A **formatted or joined** string is not a key (`"ROUND %d OF %d" % [...]` gives "ROUND 3 OF 100").
  Translate the format first: `tr("ROUND %d OF %d") % [a, b]` in a Node script, or
  `str(TranslationServer.translate("…")) % [...]` in a static function (e.g. `chapters.gd`,
  `hints.gd`, `rules.gd`). Replace sentence-building by `+` with one format string per sentence.
  Plurals: use two keys ("%d move" / "%d moves"), never append "s" in code.
- Board content is not UI text: board names, puzzle words and phrases, numbers. Do not put them
  in the table.

## Steps

1. Create `i18n/strings.csv` with header `keys,en`; key and `en` are the same English text.
   Include every rows of `tools/store_catalog/templates/shared_strings.csv` (strings from the
   shared helpers) and every player-visible string of this game: title, rules lines, button
   captions, status and feedback messages (all states: playing, mistake, solved, today's board,
   last board, hint nudges and reveals), chapter names and the chapter line, accessibility
   names and descriptions. Use Python's `csv` module to write it (quotes and commas escaped).
   Each key once.
2. Register it in `project.godot`:
   ```
   [internationalization]

   locale/translations=PackedStringArray("res://i18n/strings.en.translation")
   ```
   (merge into an existing `[internationalization]` section if there is one). Run
   `$G --headless --import` — Godot writes `i18n/strings.en.translation` next to the CSV.
3. Wrap every formatted UI string in `tr()` / `TranslationServer.translate()` as above, in every
   script that shows text (including `scripts/chapters.gd` `line()` and `name_of()` callers and
   the "Chapter complete: %s." note). Keep the English output byte-for-byte the same, so
   existing tests stay green.
4. Add to `scripts/main.gd`: `func localization_exempt() -> Array` returning the board content
   currently on screen that is not UI text (current board name, puzzle words or phrase, letters).
   Return `[]` if there is none.
5. Make `tests/test_pseudo_locale.gd` pass. It loads a pseudo-locale where every table string is
   30% longer and wrapped in ‹ ›, and fails on (a) visible label/button text that did not come
   from the table and is not exempt, (b) anything past the visible width, (c) buttons under 44 pt
   — with normal and with Larger text. Fix layout problems by letting labels wrap
   (`autowrap_mode = TextServer.AUTOWRAP_WORD_SMART` with a horizontal size flag that fills) and
   letting button rows wrap or stack (e.g. `HFlowContainer`, or a `VBoxContainer` when narrow);
   never shrink fonts below 16 px and never clip text.
6. Static check you must also run: `python3 tools/store_catalog/z4_scan.py <slug>` (repository
   root) lists string literals in `scripts/*.gd` that look like UI text but are missing from the
   table. Add the real UI ones to the table (or wrap formats in `tr()`). For a literal that is
   truly not shown to players (an internal key, a debug label), end that line with the comment
   `# z4: not ui`. It must print `z4 <slug>: 0 missing`.

## Rules

- Touch only `games/<slug>/`. Never edit shared helpers (`daily.gd`, `daily_board.gd`,
  `milestones.gd`, `display.gd`, `feedback.gd`, `motion.gd`, `safe_area.gd`, `hint_log.gd`) or
  shared tests (`test_contrast`, `test_ui_sweep`, `test_text_size`, `test_feedback`,
  `test_safe_area`, `test_daily_milestones`, `test_hint_log`, `test_daily_board`,
  `test_pseudo_locale`). Never change board content or order. Never change what English players
  see (same words, same order) — with one exception: where English reads wrong for a count of 1
  ("1 numbers", "1 squares", "2 row or column sealed"), fix it with a singular and a plural key
  and update any test that pinned the wrong text. List each such fix in the report.
- Where code decides a colour or effect by matching English text (e.g. `text.begins_with("Mistake")`),
  replace it with a language-free code from the rules, so translations cannot break it.
- **Do not run any git commands at all** (not even status/diff/show). No simulator, browser or
  screenshot tools.
- Match each file's indentation. Never weaken a check.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/`:
  `$G --headless --import`, then every `tests/test_*.gd` — all exit 0 with no `SCRIPT ERROR` /
  `Parse Error`; run the whole suite twice.
- Scratch files only in `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/.scratch/<slug>/`
  (delete when done), never `/tmp`.

## Report back (short, per game)

Number of table keys; formatted strings you wrapped; layout fixes; the `z4_scan` line; the
`pseudo locale checks=…` line; every test's rc; anything you could not do.
