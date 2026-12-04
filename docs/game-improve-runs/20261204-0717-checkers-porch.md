# Game-improve run 2026-12-04 07:17 — Checkers Porch

Game: `games/checkers-porch` (never improved before; first alphabetically among never-improved Godot games). Ideas: `games/checkers-porch/docs/improvements/ideas-20261204-0717.md` (proposal, not player-validated).

Before this run the cycle also fixed and merged the open PR streamentry/game-foundry#285 (Matchstick Post): a GDScript type-inference parse error in `board.gd` and a missing opaque 1024 `icon.png`. All checks were green before the merge.

## Ideas: all five shipped
| # | Idea | Rows | Result |
|---|---|---|---|
| 1 | A hint that says why (`scripts/hint_reason.gd`) | G8, U8, D4 | Shipped. Reviewer removed a "keeps your back row guarded" reason: it could only fire when the hinted piece can be jumped, so it would mislead. |
| 2 | "Show pieces at risk" Menu switch, off by default; drawn rim notch plus ", at risk" in the accessibility name (`R.at_risk`) | X1, A2, G8 | Shipped. The reviewer enlarged the notch after a capture showed it at about 4 px. |
| 3 | Porch ledger: 7 milestones, "New on the ledger" on the result card, "Play Walt/Rosa next" key (`scripts/ledger.gd`) | P2, P4, A6 | Shipped. Old saves load (new key `best_kings` defaults to 0, milestones are recomputed from wins). |
| 4 | "Taken here" marks: a dashed ring with a × where the neighbour took your piece, until your next tap | F6, X1 | Shipped |
| 5 | 1,000-move undo stress, save/resume round trip, E2 event list in DESIGN.md | G4, P1, E2 | Shipped. No undo bug was found. |

No image generation was needed: every visual change is drawn in code, and no store art changed.

## Files changed
`games/checkers-porch/`: `scripts/{main,board,marks,piece,rules,sheets}.gd`, new `scripts/hint_reason.gd`, `scripts/ledger.gd`; new tests `test_hint_reason`, `test_at_risk`, `test_at_risk_scene`, `test_ledger`, `test_ledger_scene`, `test_taken_marks_scene`, `test_undo_stress`; `DESIGN.md`, `README.md`, the ideas doc. New QA mode `risk`. Shared kit helpers were not touched.

## Tests (run 2026-12-04, Godot 4.7.2, from `games/checkers-porch/`)
`$G --headless --import`, then each `tests/test_*.gd` with `--headless --script`. Every file returned rc=0, with no SCRIPT ERROR, Parse Error or FAIL lines. test_scene logs one intentional "Parse JSON failed" line from its corrupt-save case.
- at_risk 8/0 · at_risk scene 11/0 · contrast 3/0 · hint reason 34/0 · ledger 27/0 · ledger scene 12/0 · rules 55/0 (includes the 200-game simulation) · safe area 7/0 · scene 18/0 · taken marks scene 14/0 · text size 3/0 (46 controls) · ui sweep 28/0 (3,000 taps) · undo stress 1,000 iterations, 961 undos, PASS. (Figures are checks/failures.)
- Captures (`tools/qa_shot.gd`, windowed): `risk` at 414×896 and 375×667, `menu`, and `win` were reviewed by eye. The notch, the taken mark, the at-risk switch and caption, and the result card with "New on the ledger" and "Play Walt next" all render without clipping.
- `check_i18n.py` was not run because store copy did not change.

## Checklist rows moved (evidence)
- G4: undo restores the full state hash over 1,000 seeded moves (`test_undo_stress.gd`). P1: the save → fresh scene → load round trip restores the same board and side to move.
- G8: the hint explains its reason (`test_hint_reason.gd`, 34 checks).
- X1/A2: the at-risk and taken marks are shapes plus accessibility text (scene tests).
- P2/P4: Porch ledger milestones and the next-neighbour key (`test_ledger*.gd`).
- E2: event list in DESIGN.md. Nothing is collected.
- F6: the neighbour's captures stay visible (`test_taken_marks_scene.gd`).

## Not verified
Not run: real iOS/Android devices, simulator, VoiceOver/TalkBack, player playtests (age fit not validated) and store review. No binaries were built or uploaded.

## Store status (step 8)
- iOS: 1.0.1 (8) was WAITING_FOR_REVIEW with automatic release (store/release-status.csv, 2026-12-03). The live re-read was not possible: `release_status.py` needs ASC_KEY_ID/ASC_ISSUER_ID/ASC_KEY_PATH, and they are not set in this session. No new build was submitted, because replacing the build would cancel the pending first review. Ship these changes as 1.0.2 after 1.0.1 is approved.
- Android: the app is not created. Play's weekly new-app limit blocked it on 2026-12-03, and the owner must tick the creation declarations. It remains open.

## Next suggested idea
A "Review this game" replay: step through the finished game's moves with Back/Forward, reusing `history`.
