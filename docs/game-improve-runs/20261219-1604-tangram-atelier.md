mode: improve

**Why improve:** forced by rule (a): Tangram Atelier 1.1.0 (build 10) is REJECTED on the App Store (guideline 4, UI cut off on iPad; see below). Started at 16:04; that session stopped after the first commit with the language work uncommitted. The 20:03 scheduled run found the lock older than 3 hours, no open game PR and this worktree untouched since 17:40, so it finished this run instead of starting a second one.

# Game improve run 20261219-1604: Tangram Atelier (tangram-atelier), version 1.3.0 (iOS build 13, Android code 13; build 12 was uploaded to App Store Connect before a CI-only menu fix and is not submitted)

Skills: gamedev:puzzle, gamedev:game-ui-ux, gamedev:godot-ui-control, gamedev:game-feel, gamedev:godot-gdscript-headless-testing.
Ideas: `games/tangram-atelier/docs/improvements/ideas-20261219-1604.md` (proposal, not player-validated).

## The five ideas

| # | Idea | Status | Evidence |
|---|---|---|---|
| 1 | "?" help sheet; rules paragraph off the play screen | shipped | `test_help_sheet` 18 checks; `test_text_budget` play screen 12 instruction words (budget 25) |
| 2 | Undo (40 steps, in memory) | shipped | `test_undo_stress` 5,328 checks (seeded random actions, undo equality, save → reload) |
| 3 | Collection seals at 1/10/25/50/99 | shipped | `test_milestones` 44 checks; seen on the win card capture ("Seal earned: First figure.") |
| 4 | The game in 39 languages | shipped | 126 keys × 38 machine drafts (**native review pending**), `build_strings.py --check` 0 errors; `test_locale` 17,087 checks (every language at 375×667 and 414×896, pseudo-locale leak and 40 % expansion, Arabic board position, save compatibility); Chinese from bundled Noto Sans SC/TC subsets |
| 5 | Store copy for 1.3.0, DESIGN.md events | shipped | `check_i18n.py`: 4,406 files, 0 problems; 75 translated listings updated (4 new bullets, new promo and release notes, the stale "game text is in English" line removed for the 41 store locales the game now speaks, replaced by a truthful "not yet in <language>" line for the other 34) |

## The App Store rejection, read and fixed
Read in App Store Connect › App Review (signed-in browser, read only): 1.1.0 (10) rejected 2026-12-12 under **Guideline 4 – Design**, reviewed on an **iPad Air 11-inch (M3), iPadOS 27.2.1**: "Parts of the app's user interface were crowded, laid out, or displayed in a way that made it difficult to use … app's user interface were cut off." The app is iPhone-only, so on iPad it runs in a phone-sized window; at 375×667 the key rows sat below the fold of a scrolling page. Fix: the play screen fits one screen at 375×667 and 414×896 in every state (first board, mid, Turn back/Flip, finished; English and German) — the figure name moves into the header, the card sizes from the height left (floor 62 % of the width), and the finished figure's empty tray folds away for the win card. New gate `tests/test_fits_screen.gd` (36 checks). Not verified on an iPad or the iPad simulator.

## Fixes made while finishing (this session)
- **Keys broke words mid-word** in German, Arabic and others at 375 px ("Rückgän|gig"). The three key rows are now `HFlowContainer`s whose keys keep whole words; a long language moves the last key to a second line. Seen in captures for de, ar, fr, ru.
- **Arabic moved the board 8 px** (the scroll bar flipped to the left). The scroll container stays left-to-right; the page inside still follows the language.
- `test_locale` treated the language picker's endonyms ("English", "Deutsch") as untranslated text; they are names, exempted as Pyramid Table does.
- `test_font_cover` required every language's letters in the bundled Latin fonts; scripts drawn by the device (Arabic, Hebrew, Persian, Urdu, Devanagari, Bengali, Thai, Japanese, Korean) are now skipped and Chinese must draw from the bundled subsets. 30 translated languages checked.
- Chinese "Turn back" reworded to 逆时针转 / 逆時針轉; French "Revenir" to "Tourner à gauche".
- Removed a leftover `tests/diag_tmp.gd`.

## Fonts
- Noto Sans SC and TC variable (SIL OFL 1.1), from `github.com/google/fonts` `ofl/notosanssc`, `ofl/notosanstc`, reused from `/Volumes/SSD/fonts/noto-cjk/`. Source SHA-256: SC `a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da`, TC `864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f`.
- Subsets (`tools/make_cjk_fonts.py`, weight 400): `fonts/NotoSansSC-Tangram.ttf` 146 KB (`241ba541…a80e`), `fonts/NotoSansTC-Tangram.ttf` 145 KB (`200919c1…7c4a`); licence `fonts/OFL-NotoSansCJK.txt`.

## Tests (from `games/tangram-atelier/`, Godot 4.7.2 headless; every log grepped for SCRIPT ERROR / Parse Error / FAIL: none)
`--import` rc=0, then each of the 18 `tests/test_*.gd` rc=0: chapter_thumbs 0 failures · contrast 3/0 · fits_screen 36/0 · font_cover 38/0 · help_sheet 18/0 · hint_piece 0 · locale 17,087/0 · milestones 44/0 · next_unmade 0 · rules 540/0 · safe_area 7/0 · scene 0 · text_budget 2/0 (12 words) · text_size 6/0 (238 controls) · turn_back 0 · ui_sweep 28/0 (3,000 taps) · undo_stress 5,328/0.
`python3 tools/build_strings.py --check`: 126 keys, 39 languages, 0 pending, 0 errors. `python3 tools/store_catalog/check_i18n.py`: 0 problems.

Captures (`tools/qa_shot.gd`, `/Volumes/SSD/game-foundry-builds/tangram-shots/`): launch, mid, help, win at 414×896; menu, mid@de, hint@zh_CN, mid@ar at 375×667; help@ja at 414×896; full-height key rows in de, ar, fr, ru. Reviewed one by one: text fits, Chinese and Japanese draw, Arabic right-to-left with the board in place.

## Checklist rows moved
Play-first "?" help sheet and text budget (founder 2026-12-13): unknown → pass (tests). G4 undo: fail → pass. P2/P4 return reason, A6 reward: seals added (player value unverified). Z4 in-game localization: 1 → 39 languages (drafts, native review pending). E2 event list: updated in DESIGN.md.

## Not verified
Real iOS/Android devices, the iPad (simulator or hardware), players aged 40+, native review of any translation. 1.3.0 also returns the App Store name to the approved "Tangram Atelier: Shape Puzzle". Store results are recorded below only as they happen.

## Next suggested step
Check 1.3.0 on the iPad simulator before the next layout change; native reviewers for de, fr, es, ja, zh_CN first.

## Store (2026-12-19)
- Builds from 0a8dcafe (all 38 CI checks green; merged as 05057c27): iOS 1.3.0 (13) IPA, Android 1.3.0 (13) AAB, signed by `build_all.sh`. Build 12 was uploaded to App Store Connect before a CI-only fix and was not submitted.
- **iOS:** the rejected 1.1.0 version became 1.3.0 with build 13 attached; name "Tangram Atelier: Shape Puzzle", en-US text, 49 localized listings, 7 new 6.9-inch screenshots and review notes (explaining the guideline 4 fix) set through the API. Resubmitted in App Store Connect (Update Review, then Resubmit to App Review). State read back by API: **WAITING_FOR_REVIEW**. An empty draft submission created by `asc_submit.py` could not be cancelled by API; it holds no items.
- **Google Play:** AAB 13 committed to production with the en-US listing, graphics, 7 screenshots and release notes (`play_publish.py`), then 86 localized listings (`i18n_store.py play`). Publishing overview: **Changes in review** (managed publishing off). Play keeps its approved title "Tangram Atelier: Brain Puzzle".
- Not approved or live on either store yet. `asc_media.py` now also edits a REJECTED version.
