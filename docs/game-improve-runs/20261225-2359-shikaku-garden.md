mode: improve

# Game improve run 20261225-2359: Shikaku Garden

**Why IMPROVE.** Forcing rule (a): this game has an open App Store rejection (guideline 4.2, 2026-12-16, not enough content and features). Passed over: Number Pyramid and Word Ladder Lane (another session is rebuilding them), Cage Hearth, Kropki Pairs and Spades Table (on the owner's hold), Tangram Atelier (1.3.0 is already with Apple), Long Acre, Hopstitch and Millpond (another task's; Long Acre waits for the owner's Publish click).

**Before it.** streamentry/game-foundry#577 (Hopstitch hint) was read, waited for until 8 of 8 checks passed, and merged. No other pull request was open.

**Skills named.** gamedev:game-ui-ux, gamedev:game-feel, gamedev:puzzle. They were chosen from the index as guides; their texts were not loaded in this run.

## Ideas: 5 shipped, 0 dropped

Proposal: `games/shikaku-garden/docs/improvements/ideas-20261225-2359.md`.

1. **A finger on a button scrolls the page.** Taken over from uncommitted work of 2026-12-25 in the worktree `release/shikaku-1.1.0-submit` (idle for 11 hours, no session found). That worktree was read, not changed.
2. **The board first, the rules behind "?".** 56 words on the first view before, 22 now (labels, without buttons, symbols and the status line). At 375x667 the lower half of a 7x7 board was off the screen; now the board and its tools fit.
3. **Draw the rectangle, and the badge counts.** The 100 gardens and today's board had two taps only. They now play like Big gardens: drag, lift, replace.
4. **Planted beds that flower.** Touching beds never share a colour, here and in Big gardens.
5. **The garden map tells the truth.** Garden 100 keeps "Solved". Found in the captures and fixed as well: the words of a solved tile lay over the chapter buttons and hid its picture, and a tap on the picture did nothing. The run of 2026-12-06 had noted that nobody had looked at that screen.

**How built.** Three Haiku agents: the touch layer, the map rules, the journey screen with its help. Integration, the colours, the map tile fix, the drag test and all review by the lead (Claude Opus 5.6). Art comes from the game's own drawing code; no image was generated, and the icon is unchanged.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file)

- `--import` rc=0; 42 of 42 files in `games/shikaku-garden/tests` rc=0, no SCRIPT ERROR, Parse Error or FAIL line. New: `test_help_sheet` (185 checks), `test_journey_drag` (46, with 600 random drags and taps), `test_garden_touch` (30), `test_garden_map_solved` (27), `test_touch_scroll` (taken over).
- **Existing tests changed:** `test_chapters` reads the chapter on the garden map, where it now stands; `test_daily_flow` follows a renamed label; `test_design_tokens` no longer asks for the "Kicker" text role, which is gone; `test_garden_thumb` and `test_store_shots` check more.
- Store text: see the pull request for the Python checks.
- Captures looked at: launch, middle, drag, hint, finished, help, map, Larger text, at 414x896 or 375x667, before and after.

**Independent review (one Sonnet agent, before the merge).** 0 critical, 0 high, 2 medium, 5 low. All seven fixed, each with a check in `tests/test_journey_drag.gd` except two: screen readers were told to choose a corner on a bed that a tap lifts; Android's Back left the game from the help sheet (it now closes the page on top, on every page); a second finger could leave a drag hanging; a slipping tap counted as a drag; a tap on a finished garden got no answer; the numbers on beds kept their size when Larger text was switched on (no check); the focus ring vanished after a "mistake" hint (no check). Restart can now be undone. The fixes were not reviewed again. Left open: if today's board stays open past midnight, its solve is recorded under the new date.

## Checklist rows moved

H1 and U3 (board visible at launch, `test_help_sheet`), F1, F2 and U5 (drag, cancelled touch, `test_garden_touch`), G4 (replace and lift in one Undo step, fuzz), A6 and H5 (flowering), P2 and U6 (map), D4 (hint reason behind "?"). H2 needs newcomers and stays open.

## Compared with rivals

Not done in this run: no rival was installed or played. The words and taps above compare this build with our own previous one only. First drag on garden 1: 1 gesture, counted from the code.

## Store pictures and text

Eight pictures from the real game (map is new, all retaken). English keywords rewritten: 98 of 100 bytes, without words the title already has; before, 48 bytes. The other 75 listing languages are unchanged. Descriptions stay true for this build.

## Not verified

Phones, the simulator (refuses unattended sessions), Android, VoiceOver and TalkBack, players, native review of 46 languages. Return reminders are not built. The store's review prompt has not been seen.

## Store (2026-12-26)

- **Merged:** streamentry/game-foundry#578 as `58ff69ec5`, 9 of 9 checks on `651146ad5`, the commit the build was made from.
- **Build 1.1.0 (11):** signed IPA and AAB. Read from the packages: version, bundle ID, iOS 15, no non-exempt encryption, three collected data types (Coarse Location, Device ID, Product Interaction; not linked, no tracking), valid signatures.
- **App Store:** build 11 uploaded. The draft is now 1.1.0, release after approval, with 50 listing languages, 8 pictures in each of two sizes, and new review notes. **Not submitted:** App Store Connect asked for a sign-in, so the App Privacy label could not be read or set.
- **Found while reading the draft back:** the review notes still said "eight original boards" and "The app makes no network requests", and the English text and support link were the old ones; `asc_new_version.py` had stopped at "What's New", which Apple refuses on a first version, and `i18n_store.py` leaves English out. Fixed: `review_items` and `promotional_text` in `docs/store/en-US.json`, sent with `review_notes.py` and `asc_listing_text.py`.
- **Google Play:** no record. Play Console asked for a sign-in too. Ready: the signed bundle, 8 pictures, a new header made from a real finished garden (`store/assets/shikaku-garden/v1/play-feature-1024x500.png`).

- **Same cause elsewhere (read only, all games not live):** the builds with statistics now in review (Battleship Harbor, Killer Sudoku Table, Quiet Shot) have correct notes. Number Pyramid and Word Ladder Lane still say "no network requests" from their old builds: run `review_notes.py` for them before their next submission.

- **The "intermittent" `test_review_request` failure is explained:** `tools/run_game_tests.sh` put its HOME under `$TMPDIR/`, and macOS ends that variable with a slash. With `//` in HOME, Godot opened the project folder as `user://`, so the test could not clear its saves. It failed on every run with `//` and never without. Fixed in the script, with `tools/tests/test_run_game_tests.py`. Not a fault of the game.

## Next

After Apple's answer: phones in TestFlight, then reasons for the journey's hints that mark squares as Big gardens do.
