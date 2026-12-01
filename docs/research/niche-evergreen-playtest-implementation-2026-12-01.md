# Eight new niche evergreen playtests and two existing projects

Date: 2026-12-01. The founder requested implementation of the ten-candidate developed-market research shortlist. This change provides engineering playtests for comparative player testing, not a production or store-release decision. Existing Kakuro and Hashi projects are reused without a duplicate binary or app record.

| Priority | Candidate | Project | Scope |
|---:|---|---|---|
| 1 | Fill-In Crosswords | [Daily Fill-In](../../games/daily-fill-in/) | 24 unique four-word crossing grids; daily cycling, undo and local resume |
| 2 | Farkle | [Farkle Table](../../games/farkle-table/) | Six-dice match to 10K, two local players or heuristic CPU; house rules |
| 3 | Logic Grid Mysteries | [Daily Logic Mystery](../../games/daily-logic-mystery/) | 12 unique three-person two-category cases, text clues and assignments |
| 4 | Cribbage | [Cribbage Table](../../games/cribbage-table/) | Six-card discard, pegging, show scoring, alternating dealer, race to 121 |
| 5 | Hashi | [Bridge Isles](../../games/bridge-isles/) | Existing project; 180 boards documented in its README |
| 6 | Codewords | [Codeword Press](../../games/codeword-press/) | 16 bank-assisted substitution mini grids, two given codes |
| 7 | Hanafuda Koi-Koi | [Hanafuda Garden](../../games/hanafuda-garden/) | Six-round local match, month matching and practice yaku; textual cards, not final art |
| 8 | Acrostics | [Acrostic Notes](../../games/acrostic-notes/) | 12 original linked-passage mini puzzles, not full newspaper acrostics |
| 9 | Kakuro | [Kakuro Compass](../../games/kakuro-compass/) | Existing guided crossing sums; 120 boards documented in its README |
| 10 | Pinochle | [Pinochle Parlor](../../games/pinochle-parlor/) | Two-player single-deck opening-meld practice variant; no auction or partner play |

## Engineering decisions

Use the repository-pinned Godot 4.7.2 and separate GDScript projects. Each new title owns its own pure rules, scene, local UI helpers, tests and explicit design brief; no new shared dependency or backend. This is intentionally a low-cost first slice, not eight variants of one releasable app. UI is a text-first controls prototype with different palette and interaction; original art, animation, audio and app icons are not complete. Saves are versioned and local: word/logic puzzles save the current board, card/dice games save completed round/deal/turn data only. No analytics SDK, device account, ads, payment, paid acquisition or store metadata.

## Verification

- JavaScript construction checks established 24 unique constrained fill-in solutions with distinct across words, 12 uniquely solved logic cases by enumeration of 36 possibilities, 16 assisted codeword solutions and 12 valid linked-letter acrostic fixtures. The independent Python fixture checker is included as a second implementation.
- Each new title includes rules tests and scene-flow tests; card tests cover scoring and match completion, puzzle scene tests cover solving, undo and save readback.
- [Dedicated CI](../../.github/workflows/niche-evergreen-playtests.yml) installs the same pinned editor as existing CI, runs the content checker, imports each project independently, and runs rule/scene scripts with marker and parse-error checks. A local Godot binary was unavailable in the authoring environment; Godot import, actual execution, Python CI and real-device builds are **not verified at commit time**. Do not claim passing tests until actual run results exist.
- Existing Bridge Isles and Kakuro were not modified or retested by this change.
- All ten are **age fit not validated**. Real device safe areas, clipping/text scale, screen-reader support, persistence interruptions, original art/branding, editorial review and difficulty calibration are pending. The practice card variants require experienced player review before release.

## Next decision, not more prototype count

Prioritize Daily Fill-In, Farkle and Daily Logic Mystery for comparative tests in US/UK with 10–15 intended adults 40+. For each, collect actual keyword/storefront competition evidence and observe first-session completion and voluntary replay. Select one to deepen; do not launch ten standalone apps. The previously approved Kakuro/Shikaku proof-of-play and Mosselora work remain intact. Reconcile current Apple review reasons before submission decisions.

The existing proposed 1K non-branded organic installs/60-day gate and genre-appropriate predeclared D7 threshold remain pilot goals, not proof of 10K MAU. No additional shipping or publishing authorization is implied.

## Flagship refinement — 2026-12-01

Original baseline [CI run](https://github.com/streamentry/game-foundry/actions/runs/46484759691) completed successfully: content checker and all eight Godot matrix jobs. The three priority titles now have deeper implementations: Daily Fill-In 70 puzzles (46 new six-word lattices), Daily Logic Mystery 24 cases (12 new four-person cases), Farkle Table illustrated dice, match lengths, opponent styles and mid-turn persistence. Independent enumeration of the expanded puzzle fixtures passed on repository readback. Updated CI and physical-device QA are separate gates. These remain playtests; visual quality, accessibility, player preference and distribution have not been established. Other seven candidates retain their prior scope.
