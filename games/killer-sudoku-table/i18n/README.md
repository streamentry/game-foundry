# Killer Sudoku Table languages

Every player-visible string goes through `I18n.t("English text")` (or the `_t` helper in
`scripts/daily.gd` and `scripts/milestones.gd`). The English text is the key. `i18n/ui/en.json`
lists every key; `i18n/ui/<locale>.json` holds one translation per key.

## Add a locale

1. Make sure the code is in the `LANGS` roster in `scripts/i18n.gd`.
2. Copy `i18n/ui/en.json` to `i18n/ui/<locale>.json` and translate every value. Keep the
   keys, the `%d` / `%s` placeholders in the same order, and the line breaks.
   Keep "Killer Sudoku Table" in Latin script.
3. Run `python3 tools/i18n_build.py --check <locale>` and fix what it reports, then run
   `python3 tools/i18n_build.py` (writes `i18n/strings.csv` and the translation list in
   `project.godot`).
4. For Chinese, run `tools/make_cjk_fonts.py` with the Noto Sans SC/TC sources.
5. Import the project (`godot --headless --import`) and run `tests/test_locales.gd`.

Run `python3 tools/i18n_build.py --scan` after adding a new `I18n.t("...")` call: it lists
literal keys missing from `en.json`. Strings that come from a runtime variable (the coach
lines, difficulty names, badge names) are listed in `en.json` by hand.

## Status

All translations are machine drafts marked **native review pending**. No language is
reviewed or validated until a native reviewer signs it off.
