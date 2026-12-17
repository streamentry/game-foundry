# In-game localization — Dominoes Table (2026-12-17)

- **Game:** `games/dominoes-table`. Branch `feat/dominoes-i18n-20261217`. Owner request: "add in-game localization to dominoes table".
- **Skills:** `gamedev:godot-ui-control`, `gamedev:game-ui-ux`, `gamedev:godot-gdscript-headless-testing`. Translations drafted by Sonnet agents (5 batches); Opus wrote the code and tests, reviewed every capture listed below and reran every test.

## Counts
| | Before | After |
| --- | --- | --- |
| In-game languages | 1 (English) | 76 (English + 75 machine drafts, **native review pending**) |
| Player-visible strings in the table | 0 | 131 (UI, help sheet, coach, status lines, settings, accessibility names, hint reasons, number words) |
| Store listing locales | 76 (unchanged) | 76 |
| Play-screen text budget (English) | within budget | within budget (`test_text_budget` unchanged and green) |

Languages: af, am, ar, az, be, bg, bn, ca, cs, da, de, el, en, es, es_MX, et, eu, fa, fi, fil, fr, fr_CA, gl, gu, he, hi, hr, hu, hy, id, is, it, ja, ka, kk, km, kn, ko, ky, lo, lt, lv, mk, ml, mn, mr, ms, my, nb, ne, nl, or, pa, pl, pt, pt_BR, rm, ro, ru, si, sk, sl, sq, sr, sv, sw, ta, te, th, tr, uk, ur, vi, zh_Hans, zh_Hant, zu. No store-supported language was left out on purpose. Word-puzzle content does not apply: dominoes has none.

## What was built
1. **String table:** every player-visible string goes through `tr()` / `I18n.t()`, including accessibility names, the kit's switch names and descriptions, hint reasons and spoken tile names ("double five"). Strings with numbers are translated before formatting. Two context keys (`mode|Draw`, `mode|Block`) separate the mode names from the verbs. Plural-sensitive lines were reworded so no language needs plural forms.
2. **Language picker:** Menu → Language lists "Device language" plus every language by its own name (✓ on the current one). Picking one rebuilds the screen in place and keeps the round. The device locale maps to the closest table (zh → Simplified/Traditional, no/nn → nb, tl → fil, iw → he, regional es/pt/fr variants); anything else is English.
3. **Fonts:** device fonts are attached explicitly for scripts Lato does not draw. Two bugs were found and fixed during the gate run:
   - Rebuilding the chain dropped the current language's font, because `has_char()` also searches existing fallbacks.
   - Picking a face from a font collection always took face 0 (Burmese drew in Black weight), because the face index must be set before the data.

   Chinese uses bundled Noto Sans SC/TC subsets (138 KB each, SIL OFL). Outside Chinese, those fonts come last, so Japanese kanji keep Japanese letterforms. If a language still cannot be drawn, the game shows English rather than blank text.
4. **Layout:**
   - Names on the board are measured, so longer words push the score along.
   - Switch labels wrap: Burmese "High contrast" was wide enough to push the menu past the screen edge in the 375-px capture.
   - The round-end "+30" stays left-to-right in Arabic and Hebrew.
   - Arabic, Persian, Urdu and Hebrew mirror the layout.
5. **Store copy:** the English description said "The game's text is in English." That is now false for the next build, so the sentence became "Menus, rules and hints are in 76 languages." in `en-US.json`, `i18n/en.json` and all 75 translated descriptions (machine drafts, native review pending). 1.0.1 (in App Review) keeps its old copy because that binary is English-only.

## Gate: `tests/test_locales.gd`
- **Table checks:** more than 30 locales, every key present, placeholders in the same order, and every picker entry has a table.
- **Per language:** switch through the picker, then check the menu, mid-round, block, help and win screens at 375×667 and 414×896 with Larger text off and on. Each screen must:
  - keep every button, switch, sheet and scroll area on screen;
  - fit text in its box, with buttons of 44 pt or more;
  - show no English string in a non-English language;
  - have a font for every letter (Chinese against the bundled fonts everywhere; other scripts on macOS);
  - keep names clear of scores.
- **Language list:** opened in English, Arabic, Traditional Chinese, Tamil and Burmese.
- **Device locale mapping:** 10 cases.
- **Off macOS:** a CI image without fonts for a script may show English, which is the designed fallback. The test lists those languages, and Chinese must always draw.

## Checks run
From `games/dominoes-table/` with Godot 4.7.2 (outside the Bash sandbox, which blocks `user://` saves): `python3 tools/i18n_build.py` ("checked 75 languages, 0 problems; built i18n/strings.csv with 76 locales and 131 strings"), `--import`, then every test. All 13 files gave rc=0 with no SCRIPT ERROR or Parse Error, and 0 failures:

| Test | Checks |
| --- | --- |
| contrast | 3 |
| help_sheet | 21 |
| hint_legal | 14,541 |
| ledger | 17 |
| **locales (new)** | **179,206** (76 locales, about 36 s) |
| opponent_level | 8 |
| rules | 122 |
| safe_area | 7 |
| scene | 85 |
| text_budget | 10 |
| text_size | 3 |
| ui_sweep | 28 (3,000 taps) |
| undo_stress | 4,206 |

The gate was checked against the bugs it should catch. Before the font fixes, it failed 1,214 checks (Arabic, Tamil and Burmese losing their font in the language list) and the Burmese header overflow.

Captures reviewed by eye with the real fonts: German, Arabic (play and menu), Simplified Chinese, Traditional Chinese help, Tamil (Larger text), Burmese (menu and play), Japanese win, Russian block, Filipino and Tamil language lists, Hebrew win, Finnish menu, and Finnish, Malayalam, Tamil and Burmese at 414×896 with Larger text.

## Not done or not verified
- **Native review:** none. Every translation is a machine draft. The agents flagged:
  - domino words ("boneyard", "tile", "double") in Romansh, Lao, Khmer, Burmese, Amharic, Swahili, Zulu, Georgian, Armenian, Mongolian, Kyrgyz, Kazakh and Azerbaijani;
  - descriptive Draw and Block mode names in most languages;
  - Hebrew "You" in the plural (אתם);
  - pt_BR, fr_CA and es_MX were derived from pt, fr and es.
- **Devices:** not run on an iPhone or Android device. Device fonts for non-Latin scripts other than Chinese were checked with macOS fonts only.
- **Competitor comparison:** in-game language counts were not collected for competing dominoes apps, so there is no claim that we lead here.
- **Store and players:** no store build or release. Age fit and demand are not validated. The nudge rule is unmet.
