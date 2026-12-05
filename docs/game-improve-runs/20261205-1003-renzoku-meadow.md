# Game improve run 20261205-1003 — Renzoku Meadow

**Game:** `games/renzoku-meadow` (first improvement run for this title; never-improved games first,
alphabetical).
**Proposal:** [`games/renzoku-meadow/docs/improvements/ideas-20261205-1003.md`](../../games/renzoku-meadow/docs/improvements/ideas-20261205-1003.md) (not player-validated).
**Version:** bumped to 1.0.2 (build 9) with truthful release notes in `docs/store/en-US.json`.

## Ideas and outcome

| # | Idea | Checklist | Result |
|---|---|---|---|
| 1 | Name the conflict: "Row 2 has two 3s." / "Row 1, columns 2 and 3 have a bar, so they must differ by one. 1 and 3 do not." The two squares pulse once | D4, X1, G8, F6 | Shipped |
| 2 | Say "bar", as the board draws it (idle and fallback status lines; no "dot" in player text) | A1, U8, D4 | Shipped |
| 3 | Neighbour sentence for the selected square: "Row 4, column 4. No bar to the left or above: not by one." | X1, A2, U8, X3, H2 | Shipped |
| 4 | Deduction trace for all 120 boards (`deduce.gd`, no guessing) | G3, L2, L4 | Shipped after lead fix |
| 5 | The meadow blooms on a solve: every bar becomes a small five-petal flower, static (same with Reduce motion) | A6, H5, F3 | Shipped |

**Review fixes (Opus):**

- Idea 4: the Haiku solver (row/column, edge arc consistency, hidden/naked singles, naked pairs)
  stalled on boards 34, 88, 95 and 111 (1-based). The test was kept strict; the lead added a sound
  "line pattern" step (enumerate the 24 orders of a row or column against candidates and in-line
  bars), used only when every simpler rule stalls. Result: 120/120 by deduction.
- A 414×896 capture of a solved board showed a pre-existing defect: the hint-focused square drew a
  white digit on the gold focus halo (low contrast). `_style()` now sets `font_focus_color` to
  `ink`. Captures (not committed): `/Volumes/SSD/game-foundry-builds/rm-shots/solve_1.5.png`
  (after) and `rm-shots-base/solve_1.5.png` (main, before).
- CSV row for the new fallback status string quoted (it contains a comma).
- `DESIGN.md` §1/§6 claimed a rule-breaking digit is refused; the code writes it. Text corrected.

## Files changed

- New pure scripts: `scripts/conflict.gd`, `scripts/deduce.gd`, `scripts/neighbours_text.gd`, `scripts/bloom.gd`.
- `scripts/main.gd` — conflict status + pulse, neighbour sentence preview, bloom drawing
  (`_bar_rect`, `_draw_bloom`, `bloom_centers`), focus font colour.
- `scripts/rules.gd` — two status strings say "bar".
- `i18n/strings.csv` — 1 key removed, 2 reworded, 15 added.
- New tests: `test_conflict.gd`, `test_deduce.gd`, `test_neighbours_text.gd`, `test_copy_truth.gd`, `test_bloom.gd`.
- `DESIGN.md` (§1, §2, §5 focus state, §6, §7, §10 QA item, level plan deduction trace),
  `export_presets.cfg` (1.0.2 / 9), `docs/store/en-US.json` (release notes).

No shared template helper was edited. Save format unchanged.

## Tests (run 2026-12-05, Godot 4.7.2, from `games/renzoku-meadow/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t ...; done
```

Baseline before changes: import rc=0, 22 files rc=0. After: import rc=0, **27 files rc=0** with no
SCRIPT ERROR / Parse Error / FAIL lines. New-test summaries: conflict 1160 checks (incl. 1000
fuzzed boards against `Rules.conflicting`), deduce 242 checks ("120/120 boards solved by
deduction, steps min 38 max 59"), neighbours text 5766, copy truth 149, bloom 16; scene 11 checks,
0 failures. `python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

## Checklist rows moved (evidence = tests above)

- G3 deduction path: unknown → pass (code evidence, all 120 boards).
- D4 calm, specific error copy: generic → specific (four named sentences).
- A6 visual reward: sweep only → static bloom visible with Reduce motion on; player reaction not measured.
- A1/U8 copy matches the drawn marker (test_copy_truth); X1/X3 selected-square relation in words.
- U4: focused tile text contrast fixed (ink on gold).

## Not verified

Physical devices, simulator, VoiceOver/TalkBack, players aged 40+ (age fit not validated), store review.

**Store copy finding (not changed this run):** the listing description says "Arrows inside the
squares point out the marked edges"; the build draws bars between squares. Fixing it touches every
locale's machine draft; next run should reword the English master and regenerate drafts.

## Next suggested idea

Reword the store description to match the bars (above), then consider optional pencil notes for
players who want to track candidates on harder boards (only if playtests show guessing).

## Store (checked 2026-12-05 after merge of PR #329)

- **iOS:** 1.0.0 (4) still `WAITING_FOR_REVIEW`. Signed 1.0.2 (9) IPA built from the PR head
  (Info.plist 1.0.2 / 9) and **uploaded** to App Store Connect (altool `UPLOAD SUCCEEDED`;
  processing). **Not submitted:** the runbook says not to withdraw a pending first review. Next
  run: when 1.0.0 is `READY_FOR_SALE`, run `asc_new_version.py` and `asc_submit.py` with
  `STORE_VERSION=1.0.2`.
- **Android:** no Play record (`APP_NOT_CREATED`). AAB 1.0.2 (9) built in
  `$STORE_OUT/renzoku-meadow/`. Not created this run: the Play weekly new-app limit was hit on
  2026-12-03 (retry no earlier than about 2026-12-09), 17 puzzle titles are queued ahead of it,
  and the create-app declarations are the owner's to tick.
- Nothing is released or live from this run.
