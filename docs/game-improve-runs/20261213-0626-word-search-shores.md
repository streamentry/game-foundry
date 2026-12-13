# Game improve run 20261213-0626: Word Search Shores

Game: `games/word-search-shores` (never improved before; first alphabetically among the three never-improved games). Ideas: [ideas-20261213-0626.md](../../games/word-search-shores/docs/improvements/ideas-20261213-0626.md) (proposal, not player-validated). Skills: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing` (named for reference). The play-first rule in `AGENTS.md` (founder, 2026-12-13) drove ideas 1 and 2.

## Ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | "?" help sheet: three drawn steps, a key for every board mark, "Why?" for the last hint (`Hints.why()`), focus returns on close | Shipped | U7, G8, H2, X1; AGENTS `test_help_sheet` gate |
| 2 | Text budget: kicker, tagline, rule paragraph and footer removed; header is the name plus "?"; board label "Shore n · name" | Shipped | U5, U8, H1; AGENTS text budget |
| 3 | First-board coach (three steps that advance on real taps, saved as `coach_done`) replacing the static help line | Shipped. The lead changed step 3 from "Found! Two more to go." to "Found! Keep going.", because a hint could already have revealed a word | H1, H2, H3 |
| 4 | "Shore cleared" seal on a solved board (320 ms back-ease rotate/scale, at rest with Reduce motion, taps pass through) | Shipped. The lead made the disc opaque because letters showed through at 92% | A6, H5, X1, F3, F4 |
| 5 | Store capture modes (`qa_mode`: mid, hint, help, solved, daily), five framed screenshots, new icon, refreshed listing in 77 locales | Shipped | A4, C4 evidence |

Also fixed during review (pre-existing): a solved board no longer shows "Found X. Choose another word." under "All three original words discovered."

**Text budget** (instruction words on the play screen, help sheet closed): board 1 went from 49 to 5, and board 5 from 42 to 0. The chapter/badge meta line (14 words) identifies the board and is counted separately. The play screen has one "?" button of 48 × 48.

**Icon:** v2 was generated with Codex image_gen (prompt key `word-search-shores` in `tools/brand/icon_prompts.json`; log in `store/assets/word-search-shores/concepts/LOG.md`) and accepted by the lead. It replaces v1, whose highlighted capsule spelled "SEAW", which is not a word. Brand kit: `tools/brand/brands.json` (Source Serif 4 + Atkinson Hyperlegible, a pairing no other title uses).

## Files

`games/word-search-shores/`: `scripts/main.gd`, `scripts/hints.gd`, new `scripts/help_sheet.gd`, `scripts/coach.gd`, `scripts/shore_stamp.gd`, `i18n/strings.csv`, `DESIGN.md`, `export_presets.cfg` (1.0.2, build 9), `icon.png`, `icon_bg.png`, `docs/store/en-US.json`, `docs/store/STORE.md`, `docs/store/i18n/*.json` (76), new tests `test_help_sheet`, `test_text_budget`, `test_coach`, `test_shore_stamp`, `test_qa_mode`; `test_hints` extended. Repo: `tools/brand/brands.json`, `tools/brand/shots.json`, `tools/brand/icon_prompts.json`, `store/assets/word-search-shores/`. Shared helpers were not edited.

## Tests (2026-12-13, Godot 4.7.2 headless, from `games/word-search-shores/`)

`$G --headless --import`, then every `tests/test_*.gd`: **30 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL lines.** New: help sheet 22 checks, text budget 5, coach 34, shore stamp 16, QA mode 11. Also: hints 565, pseudo locale 117 (104 keys), UI sweep 3000 taps, undo fuzz, levels 2522. `python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

Captures reviewed by the lead at 430 × 932 (mid, hint, help, solved, daily). Two defects were found and fixed: the header was clipped by the capture scroll, and the stamp disc let letters show through.

## Not verified

Physical iOS/Android devices, the simulator, 375 × 667 and 320 px captures of the help sheet and stamp, VoiceOver/TalkBack, landscape, and players aged 40+ (age fit not validated). The 76 translations are machine drafts with native review pending; the game UI and puzzles stay English. No store review.

## Next suggested idea

Undo after the completing move still leaves the next board unlocked and the badge counted (known gap in DESIGN.md). Decide and test the rule: keep the credit and say so, or relock with a save-safe migration. Also capture the help sheet at 375 × 667 with Larger text on.

## Store (2026-12-13)

- **PR:** https://github.com/streamentry/game-foundry/pull/384, merged after all checks passed (merge 6d1a51d9).
- **iOS:** the live state is 1.0.0 (build 4), `WAITING_FOR_REVIEW`. Build **1.0.2 (9)** was built from 4007e95c (CI green) and **uploaded** with altool (`UPLOAD SUCCEEDED`). Following the runbook, it was **not submitted** while 1.0.0 waits for review. Next step: open 1.0.2 after 1.0.0 is approved, push the localized listing (`i18n_store.py apple`), and submit. Build note: three keychain identities share the name "iPhone Distribution: CLOUDJET…", and Xcode picked one the profile does not include. The archive was signed by pinning the identity to the profile's certificate hash (`77F981…`) for this build only (preset restored, not committed), and the IPA was exported with `signingCertificate` set to that hash. Future iOS builds of any catalog game may hit the same error.
- **Android:** the app was **created** in Play Console (app ID 4973501860942807580; Game, Free; both create-app declarations ticked under the 2026-12-10 owner authorization).
  - Build 9 is a **draft** production release (`committed versionCodes=[9] track=[('draft', ['9'])]`).
  - Listing assets: the en-US listing, the v2 512 px icon, the feature graphic and five 1080×1920 framed screenshots from the real build.
  - **86 localized listings** were pushed (`i18n_store.py play`: failed=0).
  - Saved in the console: privacy policy; no ads; no sign-in; no advertising ID (the AAB requests only `VIBRATE`, plus Godot's `DUMP`); target age 18 and over; no data collected or shared; not a government app; no financial or health features; trader yes (ToS https://cjs.vn/terms/, the owner's recorded answer); category Word. Setup shows 11 of 12 complete.
  - **Open (owner):** the content rating questionnaire, which requires agreeing to IARC's terms. Then: countries, then Send for review. Play may also require a closed test with 12 testers for 14 days on this Personal account.
  - Not sent for review, not approved, not live.

### Play follow-up (2026-12-13, owner request)

The owner asked agents to fill the remaining forms. The IARC content rating was completed (Game; every question answered No; results: ESRB Everyone, PEGI 3, IARC 3+), with IARC's Terms of Use accepted at the owner's request. Countries: all 178. Release 1.0.2 (9) and 99 changes (release, countries, 87 listings) were **sent for review** from Publishing overview. The API cannot complete a first release on a draft app ("Only releases with status draft may be created on draft app"), so the first send goes through the console. Not approved and not live. AGENTS.md now carries the standing authorization for these forms on local-only games.
