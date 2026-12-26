mode: improve

# Game improve run 20261226-1008: Number Pyramid

**Why IMPROVE.** Forcing rule (a): the App Store rejected 1.0.0 under guideline 4.3(a) on 2026-12-16 (similar to apps from other developers, with only minor differences). On 2026-12-24 the owner chose new visuals and resubmission, and lifted the wait for Quiet Shot on 2026-12-25. 1.1.0 (10) was merged with new visuals but never built, uploaded or submitted. Passed over: Word Ladder Lane (about ten hours of uncommitted work in another task's worktree), Cage Hearth, Kropki Pairs and Spades Table (the owner's decision).

**Before it.** One open pull request, streamentry/game-foundry#591 (store records). It was read; its own session merged it once its 38 checks were green. No new App Store rejection in 154 apps (App Store Connect API, 2026-12-26). Google Play policy status: not checked.

**Skills loaded.** gamedev:puzzle (one solution, no guessing, graded levels, undo test), gamedev:game-ui-ux (focus kept inside the page on top, long languages).

## Ideas: 5 shipped, 0 dropped

Proposal: `games/number-pyramid/docs/improvements/ideas-20261226-1008.md`. The thought behind all five: new paint alone does not answer 4.3(a), so the play itself had to grow.

1. **Big pyramids.** 60 boards with five or six stones along the bottom, where the player writes on every stone. Three steps (add, take, the middle trick) finish each one without a guess. Every pattern of clue positions was graded, so the difficulty rises from 13 to 53 with rest boards.
2. **The quarry map.** Ten boards make a chapter and 1 + 2 + 3 + 4 is ten: each chapter is a pyramid built from solved boards. Before, a board could only be reached with Previous and Next.
3. **Play first.** Rules, a key to every mark and the hint's reason behind "?"; settings, language, privacy policy and contact in a Menu. At most 14 words on the play screen; before, the rules, a key and five switches stood on the page.
4. **37 languages** in the game (before: 1) and new listings in the same 36 translations. Machine drafts, native review pending. 40 other listing languages keep their older text, which is still true.
5. **Hints that show the sum,** and light exactly the clues that settle the stone.

Also: the store's own review request, a new header and eight store pictures from the real game, and a repaired Android icon layer (its edges were smeared).

**How built.** Eight Haiku agents: rules and levels, the big screen, the map, help and language code, and four for translations. The lead (Claude Opus 5.6) did the design, the integration, the level catalogue (the first set used the middle trick once per board at most) and all fixes. The header is composed from the game's own art; no image was generated.

**Fonts.** Manrope (SIL OFL, already in Millpond; SHA-256 3ae11c49db0455a3cc33e37d380f20fdb8c7f8b41dc07625c177e3d87a9d6ae6) for Greek, Cyrillic and Vietnamese. Noto Sans SC/TC (SIL OFL) subsets from /Volumes/SSD/fonts/noto-cjk; source SHA-256 a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da (SC), 864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f (TC). Nothing downloaded.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file, six at a time)

- 47 of 47 files rc=0, no SCRIPT ERROR, Parse Error or FAIL line. New: `test_big_rules`, `test_big_levels` (603 checks), `test_big_hints` (every hint of every step on all 60), `test_big_progress`, `test_big_screen` (1,001), `test_quarry_map` (19,060), `test_help_sheet`, `test_help_sheet_parts`, `test_i18n_code`, `test_pages`, `test_regressions` (268), `test_locales` in four parts (about 209,000).
- **A separate solver** written by the lead solved all 60 big boards to the stored answers.
- **Existing tests changed** because the behaviour did: the key to the marks is on the "?" sheet; a mistake reads "Your stones make 15, not 13."; Restart is one Undo step; the coach accepts a number typed first; `test_pseudo_locale` now opens 14 screens.
- CI's Python checks: 313 tests OK, i18n and font audits, site check, telemetry and kit sync, store text 0 problems. `check_discovery.py` structure PASS; `--release` not run (demand, native review and retention are not measured).
- Captures looked at: every screen at 375x667 or 414x896 in English, and in Russian, German, Arabic, Hebrew, Chinese, Japanese, Polish, Hindi and Thai.

**Independent review (one Sonnet agent).** 0 critical, 1 high, 4 medium, 7 low. Eleven fixed, each with a check in `test_regressions.gd` except the screen-reader stone numbers: a finished big pyramid lost its gold after Undo or Restart; keys and Tab reached pages under the one on top; stones on another board were lost when picking from the map; "Copy challenge" gave no answer; on 148 of 200 boards the lit clue did not settle the stone. Left: with Larger text on a 375x667 phone the tools of a big pyramid need a short scroll. The fixes were not reviewed again.
**Found in captures:** number keys and pyramids were mirrored in Arabic and Hebrew; "≠" and the tick had no letter in our fonts, so iOS might have drawn nothing.

## Checklist rows moved

G3, G6, L2, L3 (60 more boards, solver and uniqueness), G4 (Restart can be undone), G8 and D4 (hints), P2, P3, U6 and A6 (map), H2, U3, U5 and U7 (play first), X4 and Z4 (37 languages, right to left). H2 still needs newcomers.

## Compared with rivals (US App Store pages through the iTunes API, 2026-12-26; nothing installed or played)

"number pyramid" returns three direct rivals: Number Pyramid: Mental Math (0 US ratings), Number Pyramid: Math Puzzles (1) and Pyramid Math - Number Puzzle (5). So few ratings may mean little demand. The closest, Math Puzzles, is a school-grades app for children in 5 languages; it lets you fill any box, has hints for each box and sells its harder grades. Expected lead, untested: made for adults, everything at no cost, proven one-step reasoning, the map, 37 languages. We trail on multiplication and division, custom sizes, a scratchpad and player evidence. First 30 seconds and nudges against a rival: not compared.

## Not verified

Phones, tablets, simulators, Android, VoiceOver and TalkBack, airplane mode, players, native review of the translations. Return nudges are not built. No backup or export of progress. 

## Store (2026-12-26)

- **Merged:** streamentry/game-foundry#593 as `228c6b4b9`, 9 of 9 checks; main's own CI run green on that commit before anything was submitted. Signed 1.1.0 (10) built from it: IPA and AAB, versions, bundle ID, signatures and privacy manifest read back from the packages; no advertising ID in the bundle.
- **App Store:** build 10 uploaded, processed and submitted at 12:01 (UTC+7), WAITING_FOR_REVIEW, automatic release, submission b16817a2. The rejected submission was withdrawn first. 50 locales, eight new pictures in each of two sizes (the old rejected pictures were still in the 6.5-inch set), review notes that say what changed since the rejection. App Privacy was already right: Coarse Location, Device ID and Product Interaction, analytics, not linked, published on 2026-12-25.
- **Google Play: live.** Approved the same day; the public page shows 1.1.0 in 178 countries (read at 12:30). One change set: 1.1.0 (code 10) at full rollout, English and 86 translated listings, pictures and header, and two forms. Data safety said that nothing is collected, which was true for 1.0.2 only; now approximate location, app interactions and device or other IDs, collected, not shared, optional, analytics, encrypted, no accounts, deleted within 90 days as the policy says. The privacy policy address is runlumi.app/games/privacy. Managed publishing off. The icon sent is identical to the live one.
- **The App Store version is submitted, not approved.** Google Play is live.
- **Web page:** runlumi.app/games/number-pyramid rewritten for 1.1.0 with the new pictures, and the store snapshot refreshed for all games; the merge deploys it.

**Held up:** from about 10:55 to 11:44 this Mac had no network, not even to itself; the Android trial build and two local web tests failed for that reason and passed afterwards. The cause was not found and no setting was changed.

## Next

Apple's answer. After another 4.3(a) rejection: stop and tell the owner. The owner decides whether Android gets the new icon. Shikaku Garden still has no Google Play record.
