# Game improve run 20261210-0003: Stillness Detective

- **Game:** `games/stillness-detective/` (first never-improved Godot game alphabetically; Stickwright PR #352 from the previous run was merged first, green).
- **Ideas:** `games/stillness-detective/docs/improvements/ideas-20261210-0003.md` (proposal, not player-validated).
- **Skills:** `gamedev:game-feel`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:godot-animation`, `gamedev:audio-design`, `gamedev:godot-gdscript-headless-testing`.
- **Implementation:** five Haiku agents (ideas 1 and 5 in parallel, then 2, 3, 4 in turn); Opus reviewed every diff, fixed the defect test 5 found, tightened the case-file layout after looking at captures, and reran all tests.

## Shipped (5/5)

1. **Case Closed by lamplight** (H5, A6, F4, F5, F6): one 1.2 s eased reveal after a correct answer: amber wash, a thread from each found clue to the room centre, CASE CLOSED stamp. Reduce motion shows it at once; solved rooms keep it. `room_view.gd`, `main.gd`, `copy.gd`, `tests/test_solve_reveal.gd`.
2. **High contrast** (X4, U4): menu switch; white ground, near-black ink, deep indigo; every text pair at least 7:1 (lowest 10.1:1); thicker rings. Saved; old saves load as off. `palette.gd`, `theme_builder.gd`, `room_view.gd`, `main.gd`, `progress.gd`, tests.
3. **A soft chime and a light touch** (S1, S2, S3, F5): CC0 Kenney glass-family clips built by `tools/store_catalog/sfx.py` (mapping line added), `scripts/feedback.gd`: chime + 18 ms on a clue, solve sound + 60 ms on a case, soft error on a wrong answer, page on Next. Sound and Vibration switches, saved; old saves load as on. Nothing plays at launch.
4. **The case file** (P2, A6, L9): "Read the case file" under each solved case: numbered evidence with notes, the finding and the closing line; the list header counts closed cases. `scripts/case_file.gd` (pure), `tests/test_case_file.gd`.
5. **Evidence tests** (G4, A2, X1, P1): `tests/test_monkey.gd` (1,000 seeded random actions per case and pace; invariants, save round trip, determinism) and `tests/test_marks.gd` (marks differ by shape with colour ignored; marks at least 3:1 on walls). The mark check found a real defect: clue marks were 1.32 to 2.94:1 on four of six walls. Fixed by darkening `MARK` to `#3A6145` (all five cases) and the boathouse oil mark to `#6E5418`; lowest now 3.1:1.

Dropped: none.

## Tests (run 2026-12-10, from `games/stillness-detective/`, sandbox off for `user://`)

`$G --headless --import` rc=0, then `for t in tests/test_*.gd; do timeout 400 $G --headless --script res://$t …` with `G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`:

| Test | rc | Checks |
| --- | --- | --- |
| test_case_file | 0 | 103, 0 failures |
| test_cases | 0 | 1606, 0 failures |
| test_contrast | 0 | 21, 0 failures |
| test_feedback | 0 | 21, 0 failures |
| test_fold | 0 | 140, 0 failures |
| test_layout | 0 | 560, 0 failures |
| test_marks | 0 | 120, 0 failures |
| test_monkey | 0 | 31, 0 failures |
| test_progress | 0 | 56, 0 failures |
| test_rules | 0 | 129, 0 failures |
| test_scene | 0 | 112, 0 failures |
| test_solve_reveal | 0 | 29, 0 failures |

No `SCRIPT ERROR`, `Parse Error` or `FAIL` lines. `python3 tools/store_catalog/check_i18n.py`: 0 problems. Captures of the solved room, case list, case file and high-contrast menu at 414×896 and 375×667 (`/Volumes/SSD/game-foundry-builds/sd-shots/`, not committed) reviewed by eye.

## Checklist rows moved

G4 Partial→Pass (rules level); F4 n/a→Pass; F5 Fail→Pass (design table); F6 n/a→Pass; A2 Partial→Pass; X4 Partial→Pass; S1 Pass (now real switches); H5 Fail→Partial; A6 Fail→Partial; S2, S3 n/a→Partial; P2 Pass with more evidence.

## Store

Version 1.0.2 (build 9) with release notes. After PR #353 merged (all checks green), signed IPA and AAB were rebuilt from main `805a4249` (Info.plist 1.0.2 / 9 checked).

- **iOS:** uploaded (altool UPLOAD SUCCEEDED), version 1.0.2 opened with What's New, build 9 attached and **submitted: WAITING_FOR_REVIEW** (release AFTER_APPROVAL). 1.0.1 build 8 stays live. Not approved, not released.
- **Android:** the owner signed in and the Play app was created on 2026-12-10 (app ID 4973407342372229776, package `com.streamentry.stillnessdetective`). Listing, 512 px icon, feature graphic and five real-build screenshots (1080x1920) were uploaded with AAB 1.0.2 / 9 via the API. Content declarations were filled in the console: privacy policy, no ads, no sign-in, 18+ audience, no advertising ID, not a government app, no financial or health features, no data collected, trader yes (ToS https://cjs.vn/terms/), content rating questionnaire all No (IARC: ESRB Everyone, PEGI 3), category Puzzle, 178 countries. The first production release was **sent for review** from Publishing overview (managed publishing off, so it publishes on approval). Not approved, not live.

## Not verified

- No physical device or simulator run of this version: audio, haptics, the reveal at 60 fps and the high-contrast look on a phone are unchecked.
- No adult 40+ has played it; the reveal's tone and the case file's value are untested with players.
- L1 (60 levels) still fails: five cases.

## Next suggested idea

A breather sixth case (L6) built from the existing techniques, only after a player session shows the five-case ramp works; it would need the store copy's "five" wording updated.
