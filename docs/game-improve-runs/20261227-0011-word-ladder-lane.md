mode: improve

# Game improve run 20261227-0011: Word Ladder Lane

**Why IMPROVE.** Alternation (the last run was new) and forcing rule (a): the App Store rejected 1.0.0 (4) under guideline 4.3(a) on 2026-12-16, "similar to other apps we already submitted". The owner's decision of 2026-12-25: "Change the play" (the changed letter is entered on the ladder rung; no word cards), and the hold on it lifted. Read through the App Store Connect API at 00:12: four of our games stand rejected; Cage Hearth and Kropki Pairs wait for Apple's answer on Killer Sudoku Table, Spades Table for the owner's age-rating answer.

**Passed over, rule (b):** Persimmon Go, Hopstitch, Millpond and Long Acre are finished and wait for a sign-in to App Store Connect. The browser pane was signed out again at 00:12.

**Before it.** No open pull request, no lock, main green. The task text names /Volumes/SANDISK-Data/game-foundry; the repository is at /Volumes/SANDISK-Data/runlumi/game-foundry. The founder's uncommitted work in the main checkout was left alone, so that checkout was not updated.

**Where the work came from.** Another task had begun the new play and left it uncommitted on 2026-12-25 at 23:51 in /Volumes/SSD/launch-worktrees/game-foundry-20261226-wll; no session was working on it. Its rules, solver, wheel, ladder, first word list and design text were copied and are the core of this version. That worktree was not touched and can go.

**Skills.** The approach of gamedev:puzzle and gamedev:game-ui-ux as recorded for the runs of 2026-12-26; not loaded again.

## Ideas: 5 shipped, 0 dropped
Proposal: `games/word-ladder-lane/docs/improvements/ideas-20261227-0011.md`.
1. **You make the word.** Tap a letter, turn a wooden wheel, press Climb. Any of 2,459 words; every route that fits; two rungs to spare; hints worked out from wherever the player stands. Before: 4 to 9 word cards and one right route.
2. **The lane map.** All 200 ladders on one winding path; a star for a shortest climb; a ladder left half way is still half way later.
3. **37 languages** in the game (before: 1), right to left included. The puzzle words stay English and the listing says so.
4. **Fits every window** from 360x592 points, Android Back, privacy policy and help in the Menu.
5. **A shopfront that shows the wheel:** header, eight pictures, texts in 76 store languages, web page. The old texts described word cards.

**How built.** Haiku agents: the map, and eleven old screen tests rewritten for the wheel. Sonnet agents: five for the translations, one for the independent review. The lead (Claude Opus 5.6) did the choice, the design, the integration, the English text, the layout, the word list, the fixes and the stores.

**Art.** One new picture (header), Codex image generation, right the first time; `games/word-ladder-lane/assets/art/SOURCES.md`. The icon of 2026-12-24 stays; its Android background layer had smeared edges and was repaired.

**Fonts.** Nothing downloaded. Manrope (SIL OFL) from Number Pyramid; Noto Sans SC/TC (SIL OFL) subsets from /Volumes/SSD/fonts/noto-cjk; source SHA-256 a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da (SC), 864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f (TC).

## Found on the way
- **The word list lacked everyday words** (AKIN, UNTO, COAX, VIBE, WIFI): 171 added by hand after a comparison with the system's word list; the ladders were computed again.
- **Four words taken out, one never set as a goal,** so that "no" is a plain answer on the age-rating forms (NUDE, LUST, DOPE, DRUG; WINE). The game still accepts ordinary words such as WINE, BEER or KILL when a player types them.
- **Seen in captures, missed by tests:** the path on the map ran beside the stones; wide German and Russian buttons covered two letters of the wheel. Both are tested now.
- **Independent review: 1 high, 4 medium, 3 low, all reproduced, all fixed,** each with a check in `tests/test_regressions.gd` except the reworded help line. The high one: a double tap on the winning Climb pressed "Climb it again". The fixes were not reviewed again.
- **Found by CI:** after a language change the old pages stayed tied to the window and raised an error at every resize; fixed and tested. And the first CI run failed on a wrong word in our own status file, then on a font check that asked a machine without fonts for Arabic and Hebrew letters; the check now asks that of macOS only.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file)
- 37 of 37 files pass. Largest: `test_locales` in three parts (591,731 checks: 37 languages, ten screens, three sizes, normal and larger text), `test_hints` (11,257: every hint from 2,516 positions), `test_word_list` (7,873), `test_fit` (2,808: six window sizes), `test_solver` (2,443: a second search proves all 200 shortest routes), `test_ui_sweep` (3,000 taps), `test_undo_fuzz` (1,000 climbs).
- **Existing tests changed** because the play did: the files about word cards, dead ends and one single route went with them; `test_solver`, `test_word_list` and `test_hints` take their place. "Focus moves to Undo when no card is left" was dropped, because nothing is left without a target now.
- 317 Python tests pass. Store text 0 problems in 4,898 files. Telemetry, kit, font and i18n checks clean. `check_discovery.py` structure PASS; `--release` not run (demand, native review and retention are not measured). Not passed.
- Captures looked at: play, hint, long ladder, win, map, menu, help, languages; 375x600, 375x667, 414x896, 430x932; normal and larger text; English, German, Russian, Greek, Arabic, Japanese, Chinese; and the eight store pictures.

## Checklist rows moved
G1, G3, G8 (free entry, proven routes, hints from any position), G4 (undo fuzz, parked climb), L2, L5, L6 (200 graded ladders), P2 to P4 and A6 (map, stars), U3 and U5 (six window sizes), X4 and Z4 (37 languages), O1 to O3 (icon layer, pictures, text). H2, H3, X3 and X5 need people or a device and stay open.

## Compared with rivals (US App Store through the iTunes API, 2026-12-27; nothing installed or played)
Seventeen direct word-ladder apps; sixteen have 0 to 37 US ratings, which may mean little demand. The complaints that repeat: ladders that cannot be solved (Word Ladder, 37 ratings, 3.32), payment after five levels (Word Rungs, 22, 2.91), ads and missing daily puzzles (Word Ladder with clues, 120, 4.35). We expect to lead on ladders that are proven, nothing to pay, hints that keep to the rules and languages. We trail on clues and meanings, other word lengths, sharing with friends, ratings and any player evidence. First 30 seconds and nudges against a rival: not compared.

## Not verified
Phones, tablets, simulators, Android, VoiceOver and TalkBack, airplane mode, how long the language list takes to open on a slow phone (0.4 s on this Mac), players of any age, whether the wheel is understood without help, the review prompt, native review of 36 game and 75 store languages (weakest by the translators' own account: Romansh, Khmer, Lao, Burmese, Amharic, Zulu, Swahili, Odia, Sinhala, Georgian, Armenian). Return nudges are not built. No backup or export of progress.

## Merge
[streamentry/game-foundry#616](https://github.com/streamentry/game-foundry/pull/616), merged as e763787de, 9 of 9 checks green on the final head; main's own run green on that commit before anything was sent for review. On the way: the shared `godot` job crashed once while importing assets (signal 11 on the runner, as in the Millpond run) and passed afterwards.

## Store (2026-12-27)
- **Build:** signed 1.1.0 (11), IPA and AAB, from the game folder that main holds at e763787de (same tree hash). Read back from the packages: bundle ID, version, signatures, privacy manifest (Product Interaction, Coarse Location, Device ID; not linked; no tracking), Android permissions INTERNET and VIBRATE, no advertising ID.
- **Google Play: sent for review at 01:29 (UTC+7), not approved, not live.** First Android release of this game (app 4974646527650211861), 99 changes. New answers: IARC terms accepted, game, all questions No, rated Everyone / PEGI 3; Data safety changed from "no data" to approximate location, app interactions, device or other IDs, collected, not shared, optional, analytics, encrypted, no accounts, deleted within 90 days (as the privacy page says); privacy policy runlumi.app/games/privacy instead of an old workers.dev address. The other declarations of 2026-12-13 were left as they were and not read again. 177 countries and the rest of the world, 87 listings, managed publishing off. Two warnings, both about optional crash symbols.
- **App Store: ready, not submitted.** Build 11 is processed and attached to version 1.1.0; 50 locales; eight pictures in the 6.9 and 6.5 inch sets; review notes that say what changed since the rejection. **Blocked by a sign-in:** the App Privacy label can only be read and changed in a signed-in browser. It was last known as "Data Not Collected", which is false for this build. The browser pane was signed out at 00:12 and at 01:12.
- **Web page:** runlumi.app/games/word-ladder-lane shows the new game. Deployed by CI, Worker version ed9db573-c833-4cdc-b525-5f94fc0bbfc1, IndexNow 200 for 17 URLs.

## For the next run
1. **If the owner has signed in to App Store Connect,** seven games can move: set App Privacy for Word Ladder Lane, TriPeaks Table and Canasta Table and submit them; publish it for Long Acre and submit; create the records of Persimmon Go, Hopstitch and Millpond.
2. Word Ladder Lane: `asc_submit.py --cancel` (the rejected submission is still open), then `asc_submit.py`, both with `STORE_VERSION=1.1.0`. After another 4.3(a) rejection: stop and tell the owner.
3. The uncommitted worktree /Volumes/SSD/launch-worktrees/game-foundry-20261226-wll is superseded by this version.
4. Otherwise alternate: the next run is NEW; IR-025 (Shogi) is the next idea in the list.
