# Game improve run 20261206-0603: shikaku-garden

Game: Shikaku Garden: Box Logic (never improved before). Proposal: `games/shikaku-garden/docs/improvements/ideas-20261206-0603.md` (not player-validated).

## Ideas (all five shipped)
1. Garden map (P2, H6, U6): jump to any unlocked garden; chapter pages; tile states as words.
2. Pressed-garden tiles (A6, P2): solved tiles show a miniature of their finished beds; no spoilers on other tiles.
3. Hints that teach their reason (G3, G8): forced / only_one / strip / fewest; deduction trace over 100 gardens.
4. Specific rejection messages (D4, U8, H2).
5. Design evidence (E2, A1): DESIGN.md typography/sound/display options synced, README says 100 gardens, new token test.

## Files
`games/shikaku-garden/`: scripts (garden_map, garden_thumb new; main, hints, rectangle_rules), i18n/strings.csv, tests (new: garden_map, garden_thumb, hint_reasons, rule_messages, design_tokens), DESIGN.md, README.md, docs/improvements.

## Tests (Godot 4.7.2 headless, HOME redirected, run by the lead)
`--import` rc=0, then all 27 `tests/test_*.gd` rc=0 with no SCRIPT ERROR / Parse Error / FAIL lines. Trace: `TRACE gardens=100 steps=795 forced=586 only_one=66 strip=30 fewest=113`. Store copy unchanged, check_i18n not run.

## Checklist rows moved
G3/G8 (hint reason + trace, test_hint_reasons), D4 (rule messages, test_rule_messages), P2/U6 (garden map, test_garden_map), A6 (thumbs, test_garden_thumb), A1/C1 evidence (test_design_tokens).

## Not verified
No device, simulator or screenshots (the map at 375x667 and with Larger text is unchecked visually; tile label fit unseen), no players, no store review. No image generation used.

## Store
iOS 1.0.0 (4) still WAITING_FOR_REVIEW (checked 2026-12-06); Play app not created. See PR for what was done.

## Next idea
Look at real captures of the map; mark the last garden solved reliably (use the milestones set); a first-board coach.

## Store (updated 2026-12-06)
Built 1.0.2 (9) from commit 4b2b3be8. iOS: IPA uploaded to App Store Connect (altool UPLOAD SUCCEEDED); NOT submitted, because 1.0.0 (4) is still WAITING_FOR_REVIEW. Not live. Android: AAB built, not uploaded; the Play app does not exist (weekly new-app limit, owner declarations).
