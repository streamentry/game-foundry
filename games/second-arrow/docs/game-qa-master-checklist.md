# Game QA Master Checklist

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

One checklist every Game Foundry game must pass before release, and the evidence that tells us whether it is becoming a hit. It applies to our puzzle, word, card and board games for adults 40+ (see `AGENTS.md`), and works for any casual mobile game.

## Read this first

- **No checklist guarantees a hit.** A hit is a market result: players find the game, enjoy it, come back, and tell others. This list removes the reasons good games fail (confusion, bugs, thin content, ugly or unreadable screens, a weak store page) and defines the measurements that prove or disprove a hit. A game that passes every **Ship gate** is *ready*; it is a *hit* only when the **Hit signals** in §19 are measured and met.
- **Every item needs evidence**, not opinion: a test result, a screenshot, a measured number, a playtest note. Mark each item `Pass`, `Fail`, or `Unknown` (never guess; `Unknown` counts as `Fail` for a Ship gate).
- **Two tiers:**
  - **[SHIP]**: must pass before store submission. One failure blocks release.
  - **[HIT]**: what separates a good game from a chart game. Aim to pass most at launch; they become required for featuring, paid acquisition or a sequel.
- Do the sections in order. A game that fails §1–§4 should not get art or store polish yet (`AGENTS.md`: simplify and test before polishing).

---

## 1. Concept and demand

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| C1 | SHIP | A real player need | One sentence states what the player gets ("a calm daily logic puzzle with one fair answer") and who it is for (adults 40+, which band). | The game's `DESIGN.md` header. |
| C2 | SHIP | Original | No copied name, art, levels, sound or trade dress; generic mechanics only. | Asset list with source or "original"; level generator in `tools/levelgen/`. |
| C3 | HIT | Search demand exists | The target search term has measured volume in the launch storefront, recorded with source and date. | `docs/research/` keyword sheet; never a guess. |
| C4 | HIT | Clear difference from the top 5 competitors | We name the specific thing we do better (readability, no ads, no timer, fair rules, offline) and it is visible in the first screen. | Competitor table with screenshots and dated review quotes. |
| C5 | HIT | Fits what 40+ players say they play for | The game delivers at least two of: fun, relaxation, mental challenge, problem solving (AARP: 86%, 79%, 78%, 74% of 50+ players cite these). No health or "brain training" claims without evidence. | Playtest notes (§18) quoting players. |

## 2. The hook: the first 60 seconds

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| H1 | SHIP | Playing within 10 seconds of launch | No sign-up, no consent wall, no long intro. First tap is a real move on a real board. | Stopwatch on a cold start, on a device. |
| H2 | SHIP | The goal is understood without reading a manual | 4 of 5 first-time testers can say what "solved" means after the first board. | Playtest (§18). |
| H3 | SHIP | A first win inside 2 minutes | Level 1 can be solved by a newcomer in under 2 minutes; it teaches one rule only. | Playtest timings; level 1 solver effort is the lowest in the game. |
| H4 | HIT | An "aha" moment in the first 3 levels | Level 2 or 3 asks the player to use the rule in a way level 1 did not show. | Designer note per level; tester reaction. |
| H5 | HIT | The first win feels great | Solving triggers a distinct, satisfying response (motion, color, sound, haptic) within 100 ms. | Screen recording; §6. |
| H6 | HIT | A reason to tap "next" | After the first win the next board is one tap away and visibly a little different (new size, new twist, new picture). | Screen recording of level 1 → 2. |
| H7 | HIT | Tutorial measured as a funnel | Every teaching step logs an event so drop-off per step can be seen (GameAnalytics, Unity FTUE guidance). | Analytics plan (§17). |

## 3. Core loop and gameplay

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| G1 | SHIP | One clear loop | Read board → decide → act → instant feedback → solve → next. Each step is visible on screen. | `DESIGN.md` loop diagram matches the build. |
| G2 | SHIP | Rules are correct and complete | Pure, UI-free rules with tests; every reachable state is handled; no soft-lock. | `tests/test_rules.gd` passes headless. |
| G3 | SHIP | Fair: solvable by reasoning | Logic puzzles have exactly one solution reachable without guessing; other puzzles are provably solvable. | Exhaustive solver per level (§4 L2). |
| G4 | SHIP | Mistakes are cheap | Undo and restart are always available; no move is irreversible without warning. | Scene test: random move, undo, compare full state hash (1,000×). |
| G5 | SHIP | A valid answer is never marked wrong | Grader accepts every answer that satisfies the rules, not only the authored one. | Test that builds an alternative valid answer and expects acceptance. |
| G6 | HIT | Depth over time | New mechanics or twists keep arriving: introduce → test → combine (one new idea every 8–12 levels). | Level plan in `DESIGN.md`. |
| G7 | HIT | Session fits real life | A typical board takes 1–5 minutes; the game can be left and resumed mid-board without loss. | Playtest timings; kill-app test resumes exact state. |
| G8 | HIT | Optional help that does not spoil | A hint reveals one next deduction, not the answer; using it is never punished harshly. | Hint test per level. |

## 4. Levels and content

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| L1 | SHIP | Enough levels at launch | **At least 60 levels** (never fewer than 50). **[HIT] 100+ levels**, or 60 plus a daily/endless mode. Mature puzzle hits carry 1,000–2,000+ levels; launch with a runway, then grow. | `COUNT` in the level factory; `test_levels.gd` asserts it. |
| L2 | SHIP | Every level verified | Generator proves each level valid; logic levels have exactly one solution (exhaustive solver, also re-checked by the game's own solver in tests). | `tools/levelgen/<slug>.py` output; `test_levels.gd`, `test_rules.gd`. |
| L3 | SHIP | No duplicates | No two levels equal under rotation, reflection or relabeling. | Symmetry check in `test_levels.gd`. |
| L4 | SHIP | Smooth difficulty ramp | Levels ordered by measured solver effort; no level is much harder than the next 5; board size grows in steps. | Effort curve printed by the generator; spot-check plot. |
| L5 | SHIP | Teach before testing | Each new rule appears first where failure is cheap and alone, then under pressure, then combined. | Level plan; first appearance of each mechanic listed. |
| L6 | HIT | Rest beats | Every 8–10 levels, one easier "breather" level with a reward feel (a picture, a new theme, a milestone). | Level plan. |
| L7 | HIT | Content runway | At least 10 hours of play for a player who plays 15 minutes a day, before content runs out. | Median solve time × level count. |
| L8 | HIT | Content pipeline | A tested generator can add 20+ new verified levels per month without code changes. | Generator run with a new seed range. |
| L9 | HIT | Names and themes delight | Each level has a short, distinct, tasteful name; themed packs (garden, harbor, winter) give a sense of journey. | Level list review. |
| L10 | HIT | Word content is common and clean | Word games use only everyday, inoffensive words; filler letters never spell offensive words in any direction; no word overused (cap reuse). | Curated word list in generator; blocklist scan; reuse count test. |

## 5. Difficulty and fairness

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| D1 | SHIP | No luck-based failure in logic games | Outcome depends on reasoning, not random draws or reflexes. | Rules review. |
| D2 | SHIP | No timers by default | Timers, if any, are optional and off by default. | Settings screen. |
| D3 | HIT | Measured completion curve | ≥ 90% of players who start level 1 finish it; no single level loses > 10% of players who reach it. | Analytics funnel per level (§17). |
| D4 | HIT | Challenge without humiliation | Error feedback is calm and specific ("two stars touch"), never mocking or loud. | Copy review. |

## 6. Game feel and animation

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| F1 | SHIP | Every tap answers | Visible response within 100 ms on every input (press state, scale pop or highlight). | Screen recording at 60 fps. |
| F2 | SHIP | Animation never blocks input | Inputs during animations are queued or ignored, never lost or applied mid-resolution; nothing longer than about 0.3 s gates a move. | Scene test that taps during animation. |
| F3 | SHIP | Reduce motion | A setting turns off shakes, bursts and large movement; the game stays fully playable. | Motion test with the setting on. |
| F4 | SHIP | Effects return to rest | Every tween ends at its exact rest value; no drift, no stuck scale. | `test_motion.gd`. |
| F5 | HIT | Proportional juice | Small actions get small feedback; solving gets the biggest moment (motion + color + sound + haptic). Bright flashes stay at or below 3 per second (WCAG 2.3.1). | Feedback tier table in `DESIGN.md`. |
| F6 | HIT | Easing everywhere | Movement uses ease-out or overshoot, never linear snaps. | Code review of tweens. |

## 7. Art and visual identity

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| A1 | SHIP | One coherent style | Palette, type and shapes come from the game's `DESIGN.md` tokens; no stray default colors or fonts. | Screenshot review against tokens. |
| A2 | SHIP | Board reads at a glance | Cell states (empty, marked, filled, error, solved) are distinct by shape or symbol, not color alone. | Grayscale screenshot test. |
| A3 | SHIP | Original, rights-clear assets | Every asset is original or licensed, with a record. | Asset register. |
| A4 | HIT | Distinctive, not template | Passes the anti-template check: hierarchy by scale, intentional spacing, depth or texture, a point of view; would look real in a store screenshot. | Design review with screenshots. |
| A5 | HIT | Adult, not "senior" | Mature and calm; no infantilizing visuals or aging stereotypes (`AGENTS.md`). | Design review; tester comments. |
| A6 | HIT | Visual reward | Solving reveals something worth seeing (a picture, a lit scene, a color bloom). | Screen recording. |

## 8. UI, layout and readability

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| U1 | SHIP | Safe area respected | Nothing important under the notch, Dynamic Island, rounded corners or home indicator; background may bleed. | `test_safe_area.gd` + screenshots on a notched device. |
| U2 | SHIP | Text ≥ 16 px (canvas units at 414 px width) everywhere | All labels, clues and digits are 16 px or larger; key text 18 px+. | Font-size grep; screenshots. |
| U3 | SHIP | Touch targets ≥ 44 pt | Every interactive element is at least 44 × 44 pt, with spacing so neighbors are not hit by mistake. | Layout test; cell size printed per board size. |
| U4 | SHIP | Contrast | Text and key symbols ≥ 4.5:1 against their background (3:1 for large text and icons). | Contrast script on the palette. |
| U5 | SHIP | Works at every size we ship | No clipping or overlap at 375×667, 414×896, largest iPhone, and (if supported) iPad and landscape; 150% system text if supported. | Size-sweep screenshots. |
| U6 | SHIP | Always a way back | Every screen has an obvious back/close; progress is never lost by leaving. | Click-path review. |
| U7 | HIT | Settings are visible | Text size, contrast, reduce motion, sound and haptics are reachable in one tap from the game screen. | Screenshot. |
| U8 | HIT | Plain language | UI text readable at a lower-secondary level (Xbox XAG guidance); no jargon. | Copy review. |

## 9. Accessibility (adults 40+)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| X1 | SHIP | Never color-only | Every color cue also has a symbol, number, pattern or label. | Grayscale and color-blind simulation screenshots. |
| X2 | SHIP | No fast gestures required | Every action works with a single tap; drag or swipe is optional. | Play-through using taps only. |
| X3 | SHIP | Screen reader labels | Interactive controls expose names (VoiceOver/TalkBack); board cells announce row, column and state. | Accessibility inspector pass. |
| X4 | HIT | Adjustable presentation | Larger text option, high-contrast option (target 7:1), and reduce motion. Older players benefit most from personalization over one fixed design. | Settings test. |
| X5 | HIT | Tested with 40+ players | Sessions with adults in the target age bands (40–49, 50–64, 65+) recorded per §18. | Playtest file. |

## 10. Audio and haptics

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| S1 | SHIP | Silent by choice | Separate sound and haptics toggles; game is fully playable muted. | Settings test. |
| S2 | HIT | Sound that rewards | Soft, original sounds for place, clear, error and solve; the solve sound is the most satisfying. No sound plays on launch without a tap. | Audio review. |
| S3 | HIT | Haptics | Light haptic on placement and a distinct one on solve (iOS/Android), toggleable. | Device test. |

## 11. Progression and retention design

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| P1 | SHIP | Progress is safe | Progress saves after every move; survives app kill, update and low storage; corrupted saves reset cleanly with a message. | Save tests incl. corrupted file. |
| P2 | HIT | Visible journey | The player sees how far they have come and what is next (map, chapter, collection). | Screenshot. |
| P3 | HIT | A reason to return tomorrow | A daily puzzle or daily set, with gentle streaks that forgive a missed day. | Feature test. |
| P4 | HIT | Milestones | Rewards at 10, 25, 50, 100 levels (new theme, picture, badge). | Level plan. |
| P5 | SHIP | No dark patterns | No fake urgency, guilt messages, loot boxes, or punishing streak resets. | Copy and design review. |

## 12. Monetization (when added)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| M1 | SHIP | Honest and declared | Whatever model is used is shown on the store page and matches the privacy and data-safety answers. | Store listing vs build. |
| M2 | SHIP | Fair | No pay-to-progress walls in the core path; ads (if any) never interrupt a board in progress and never auto-play sound. | Click-path review. |
| M3 | HIT | One-time "remove ads / unlock all" option if ads exist | A clear one-time purchase; restore purchases works. | Purchase test in sandbox. |

## 13. Technical quality and performance

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| T1 | SHIP | Launch to playable < 3 s | Cold start on a mid-range device reaches the board in under 3 seconds. | Device timing. |
| T2 | SHIP | Smooth | 60 fps during play and animation on a mid-range phone; no frame over 50 ms on input. | Profiler capture. |
| T3 | SHIP | Crash-free | 0 crashes in the full test run and in a 30-minute monkey test; store target ≥ 99.5% crash-free sessions after launch. | Test logs; store vitals. |
| T4 | SHIP | Offline | Fully playable in airplane mode. | Device test. |
| T5 | SHIP | All tests pass headless | Every `tests/test_*.gd` exits 0 with no `SCRIPT ERROR`/`ERROR:` lines. | CI or `tests_all.log`. |
| T6 | SHIP | Real device check | Launch, play, solve, background, resume on at least one real iPhone and one real Android phone. | Device notes with OS versions. |
| T7 | HIT | Small and frugal | Download under 150 MB; no noticeable battery drain or heat in a 30-minute session. | Build size; device test. |

## 14. Localization

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| Z1 | SHIP | Store copy in all target locales | Title, subtitle, description and keywords for every listed locale, within store limits. | `check_i18n.py` reports 0 problems. |
| Z2 | SHIP | Copy matches the build | Store text states the current level count, board sizes and modes; no stale numbers. | Grep for old counts; compare to `COUNT`. |
| Z3 | HIT | Native review for top markets | At least the launch market plus the next two markets reviewed by a native speaker. | Review record per locale. |
| Z4 | HIT | In-game text localized | UI strings in string tables; layouts grow for 30% longer text. | Pseudo-locale screenshot. |

## 15. Store page and discoverability (ASO)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| O1 | SHIP | Icon reads at 60 px | Recognizable at small size, no text, distinct from the other games we publish and from top competitors. | Icon contact sheet at 60 px. |
| O2 | SHIP | Screenshots show real play | Real gameplay frames, not title art (Apple 2.3.3); the first screenshot sells the core promise in one look. | Screenshot set review. |
| O3 | SHIP | Honest description | Says what the game is, how it plays, and what it does not do (no ads, no account) truthfully. | Copy vs build. |
| O4 | HIT | Keyword-targeted title and subtitle | Title or subtitle contains the target search term without stuffing. | ASO sheet. |
| O5 | HIT | Preview video | 15–30 s video of real play, first 3 seconds show a solve. Test it: video does not always win. | Product Page Optimization test. |
| O6 | HIT | Tested conversion | Icon and first screenshot A/B tested (Apple Product Page Optimization, Play store listing experiments). Game page conversion benchmarks vary widely (about 1% to 5%); beat our own baseline. | Test results. |

## 16. Store policy and compliance

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| R1 | SHIP | Complete, not a demo (Apple 2.1) | No placeholder, "prototype", "test" or developer notes visible to players; all features work. | Text grep for "prototype", "TODO", "test", "debug" in player-facing strings; full play-through. |
| R2 | SHIP | Review notes ready | App Review notes cover purpose, audience, how to play, external services, regional differences; a physical-device screen recording is attached when requested. | `review_notes.py` output; recording link. |
| R3 | SHIP | Not spam (Apple 4.3) | Each app is a distinct product with its own mechanic, content and design, not a reskin; similar games are bundled rather than shipped as many near-copies. | Portfolio review before submission. |
| R4 | SHIP | Privacy answers true | App Privacy / Data safety match what the binary does; privacy policy URL live. | Network audit of the build. |
| R5 | SHIP | Ratings and audience | Age rating questionnaire answered; target audience declared; no child-directed claims unless designed for it. | Store console record. |
| R6 | SHIP | Owner declarations | Trader status, export compliance, content rights done by the account owner. | Console record. |

## 17. Analytics and experiment readiness

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| E1 | HIT | Privacy-respecting measurement | Store-provided analytics (App Store Connect, Play Console) reviewed weekly; any in-app analytics is disclosed, consented where required, and minimal. | Privacy review. |
| E2 | HIT | Key events defined | First launch, level start, level solve, level quit, hint, daily play. | Event list in `DESIGN.md`. |
| E3 | HIT | Retention targets written before launch | Numeric D1, D7, D30 targets recorded in the decision log before data arrives (`AGENTS.md`). | Decision log entry. |

## 18. Playtest evidence

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| Q1 | SHIP | Internal play-through | Someone other than the builder plays levels 1–10 and 3 random later levels on a device and reports confusion points. | Notes file. |
| Q2 | HIT | 5 adults 40+, unguided | 5 testers from the target bands play 15 minutes with no help; record time-to-first-solve, where they got stuck, what they said, whether they would play again (4 of 5 yes). | `docs/qa/<slug>-playtest-<date>.md`. |
| Q3 | HIT | Fixes re-tested | Every issue found by ≥ 2 testers is fixed and re-tested. | Issue list with status. |

## 19. Hit signals (measured after launch)

These decide whether a game is a hit. Targets are written into the decision log before launch. Published benchmarks differ by source; these are the working targets for a puzzle game.

| Metric | Good | Hit | Source context |
|---|---|---|---|
| D1 retention | ≥ 35% | ≥ 40% | Puzzle D1 ~30–32%; top-10% games ~40% (GameAnalytics, Mistplay via Segwise). |
| D7 retention | ≥ 15% | ≥ 20% | Puzzle D7 ~12%; top quartile 20%+. |
| D30 retention | ≥ 6% | ≥ 10% | Puzzle D30 ~5%; top quartile 10%+. |
| D7 / D1 ratio | ≥ 0.40 | ≥ 0.50 | Shows the loop holds after day one. |
| Store rating | ≥ 4.5 | ≥ 4.7 | With at least 50 ratings. |
| Product page conversion | above our own baseline | +20% over baseline after tests | Benchmarks vary 1–5%; traffic source dominates. |
| Organic installs | experiment goal: 1,000 non-branded in 60 days (`AGENTS.md`) | sustained growth without paid ads | Install attribution required. |
| Crash-free sessions | ≥ 99.5% | ≥ 99.8% | Store vitals. |
| Level funnel | no level loses > 10% | no level loses > 5% | Per-level analytics. |

**Rule:** if D1 < 25% or D7 < 8% after 1,000 installs, stop adding content and fix the first session (§2–§3). If the rating falls below 4.2, read every 1–3 star review and fix the top complaint before anything else.

---

## Release gate summary

A game may be submitted only when:

1. Every **[SHIP]** row in §1–§16 and §18 Q1 is `Pass` with evidence linked.
2. The level count is ≥ 60 and `test_levels.gd` proves it (L1–L3).
3. All tests pass headless, and a real-device check is recorded (T5, T6).
4. Retention targets are written in the decision log (E3).
5. The owner has authorized the submission (`AGENTS.md`).

A game is called a **hit** only when §19 targets are met on real data. Until then it is "ready", never "a hit".

## Current catalog status (33 Godot games, 2026-11-29)

Honest snapshot so the checklist is used, not admired:

- **Passing today:** 60 verified levels per game with no duplicates (L1–L4); safe-area insets in code (U1, code half); text ≥ 16 px (U2); offline, no ads, no account (T4, M1); store copy in 76 locales matches 60 levels (Z1, Z2); no developer notes in player text (R1); all headless tests pass (T5).
- **Failing or unknown (block a "ready" verdict):** no real-device check (T6) and no notched-device screenshot (U1); no 40+ playtests (Q2, X5); **no audio or haptics in any game (S2, S3)**; a hint button only in Takuzu Lab (G8); a daily mode only in Good Eye and Takuzu Lab (P3); no game-specific event-funnel analytics plan or written retention targets (E1–E3); screen-reader labels exist in all 33 games but are untested with VoiceOver and TalkBack (X3); difficulty ramps measured by solver, not players (D3); translations not native-reviewed (Z3); store preview videos and A/B tests not done (O5, O6); Apple 4.3 risk from 33 similar apps on one account remains (R3).

## Sources

- AARP, gamers 50+ studies (2023 and 2026): https://www.aarp.org/research/topics/technology/info-2023/2023-gamers-50-plus.html and https://www.aarp.org/press/releases/2026-10-22-aarp-gaming-study/
- Retention benchmarks: GameAnalytics 2026 benchmarks via https://gamedevreports.substack.com/p/gameanalytics-mobile-and-pc-game ; Segwise genre table https://segwise.ai/blog/mobile-gaming-app-user-retention-strategies ; Playio https://blog.playio.co/d1-d7-d30-retention-benchmarks-2026 ; Game Growth Advisor https://gamegrowthadvisor.com/blog/2026-03-17-mobile-game-kpis-benchmarks-2026/
- First-time user experience: GameAnalytics https://gameanalytics.com/blog/tips-for-a-great-first-time-user-experience-ftue-in-f2p-games ; Unity https://unity.com/how-to/10-first-time-user-experience-tips-games ; Apple onboarding for games https://developer.apple.com/app-store/onboarding-for-games/
- Accessibility: Game Accessibility Guidelines https://gameaccessibilityguidelines.com/ ; Xbox Accessibility Guidelines https://learn.microsoft.com/gaming/accessibility/guidelines ; Unity accessibility basics https://unity.com/blog/video-game-accessibility-basics ; seniors' mobile UI study https://arxiv.org/abs/2504.12690 ; JMIR Serious Games 2021 guidelines for adults 50+ https://games.jmir.org/2021/2/e24449
- Store pages: Apple Product Page Optimization https://developer.apple.com/app-store/product-page-optimization ; GameAnalytics store page essentials https://www.gameanalytics.com/blog/5-essentials-top-performing-game-app-store-page ; AppTweak conversion guide https://www.apptweak.com/en/aso-blog/app-store-conversion-rate
- Store policy: Apple App Review Guidelines https://developer.apple.com/app-store/review/guidelines/ ; June 2026 tightening of 4.3 https://9to5mac.com/2026/06/09/apple-tightens-app-review-guidelines/
- Content scale: live ops trends in mobile puzzle https://naavik.co/digest/live-ops-trends-powering-mobile-puzzle/ ; level design for mobile puzzle games https://gamedeveloper.com/design/the-player-s-progress-designing-levels-for-mobile-puzzle-games
- Studio skills used: `gamedev:puzzle`, `gamedev:level-design`, `gamedev:game-ui-ux`, `gamedev:game-feel`.

---

## Status for The Second Arrow (MM-002)

Filled 2026-11-29 for `games/second-arrow/` (prototype, not release-approved). Status: **Pass** (with the test or file that proves it), **Fail**, **n/a**, **Pending** (needs adults 40+ or the owner), or **Blocked** (no physical device; the Godot 4.7.2 simulator library is x86_64-only, so no iOS Simulator run). Unknown counts as Fail for a Ship gate. Verdict: **not ready for release**.

| ID | Tier | Status | Evidence or reason |
|---|---|---|---|
| C1 | SHIP | Pass | DESIGN.md header states the ridge concept and the audience line (adults 40+, band not validated). |
| C2 | SHIP | Pass | No imported art or audio; all drawing is code, all text is original (copy.gd, README). |
| C3 | HIT | Pending | No keyword volume measured; no ASO data used. |
| C4 | HIT | Pending | No competitor table written. |
| C5 | HIT | Pending | Needs playtest quotes (docs/playtest.md). |
| H1 | SHIP | Pending | Cold-start stopwatch not run. The first screen is the board; the first Start press opens How to play, then Got it starts the run. |
| H2 | SHIP | Pending | Needs unguided adults 40+ sessions (docs/playtest.md). |
| H3 | SHIP | Pass (model) | Stage 1 is won in 53 s of game time by the scripted Slow absorb policy (test_levels output). Not a human measurement. |
| H4 | HIT | Pending | Aha design (absorb versus dodge) is not yet tested with players. |
| H5 | HIT | Fail | Win shows a text line only; no sound, haptic or visual reward. |
| H6 | HIT | Fail | Next stage button exists (test_scene), but stage 2 differs little from stage 1 (same six waves). |
| H7 | HIT | Fail | no game-specific event-funnel analytics; the brief forbids analytics in this prototype. Needed before launch. |
| G1 | SHIP | Pass | Telegraph, choose, land, dissolve, win or lose loop matches DESIGN.md (test_scene). |
| G2 | SHIP | Pass | test_rules.gd 5275 checks; test_levels.gd 518 checks; test_progress.gd 48; test_scene.gd 116. |
| G3 | SHIP | Pass (model) | No logic grid. Every stage is winnable at Slow by one tap every 2 s (test_levels). |
| G4 | SHIP | Fail | Taps are final; there is no undo. Restart is available at all times. |
| G5 | SHIP | n/a | No authored answers. |
| G6 | HIT | Fail | One mechanic only; no new mechanic across stages. |
| G7 | HIT | Pass | Saved run resumes after leaving or losing focus (test_progress resume, test_scene). |
| G8 | HIT | Pass | Hint after 2 losses (question), plainer after 4 (test_levels hint tiers, test_scene). |
| L1 | SHIP | Pass | 60 stages (STAGE_COUNT); test_levels.gd asserts at least 60. |
| L2 | SHIP | Pass (model) | Every stage has a deterministic run; Slow absorb wins all 60 and dodge loses all 60 (test_levels). |
| L3 | SHIP | Fail | Each stage has its own seed, but schedule-level duplicate check not built. |
| L4 | SHIP | Pass | Waves rise 6 to 15, Normal speed 0.9 to 1.3, gaps 1.0 to 0.9 (monotone check in test_levels). |
| L5 | SHIP | Pending | Rules are not introduced in stages; the controls are explained once in How to play. |
| L6 | HIT | Fail | No breather stages. |
| L7 | HIT | Fail | About 1 to 2 minutes per stage; roughly 1 to 2 hours of content in total. |
| L8 | HIT | Pass | STAGE_COUNT and stage(i) are code; test_levels checks every stage on each run. |
| L9 | HIT | Fail | Stages are numbered only; no names or themes. |
| L10 | HIT | n/a | No word content. |
| D1 | SHIP | Pass | Stage seeds are fixed; no random draws at play time; no reflex route (tests above). |
| D2 | SHIP | Fail | The arrow schedule is a timer; it cannot be turned off. Slow pace is the gentlest option and Pause stops the clock. |
| D3 | HIT | Pending | Only simulated curves (test_levels ramp table). No player data. |
| D4 | HIT | Pass | Feedback is calm text ("Steadiness ran out. Restart when you are ready."). Copy review by the owner still pending. |
| F1 | SHIP | Pass | Button pressed styles and immediate state change. Frame timing not profiled. |
| F2 | SHIP | n/a | No animations. |
| F3 | SHIP | Pass | Reduce motion draws and taps arrows on straight paths; the rules are unchanged (test_scene: flag follows settings, seeded run identical on and off). The game has no pulsing rings, shakes or tweens. |
| F4 | SHIP | n/a | No tweens. |
| F5 | HIT | Fail | No proportional feedback tiers. |
| F6 | HIT | n/a | No tweens. |
| A1 | SHIP | Pass | Palette and Theme are built from palette.gd, which holds the DESIGN.md colours. |
| A2 | SHIP | Pass | Shapes differ: triangle (First Arrow), circle or square (Second Arrow), diamond (hot). Labels written out. Grayscale screenshot not run. |
| A3 | SHIP | Pass | No external assets. |
| A4 | HIT | Pending | Design review with screenshots not done. |
| A5 | HIT | Pass | Calm copy without infantilising visuals; owner review pending. |
| A6 | HIT | Fail | Solving reveals nothing visual. |
| U1 | SHIP | Blocked | SafeArea.attach(content) is in place (one-path code). No notched device. Desktop insets are zero. |
| U2 | SHIP | Pass | Body 22 px, small 18 px, title 32 px at 100% (theme). test_layout checks fonts at least 16 px. |
| U3 | SHIP | Pass | Buttons 56 px minimum, stage tiles 112 by 72; test_layout requires 48. |
| U4 | SHIP | Pass | test_contrast.gd 9 checks, every pair at least 4.5:1. |
| U5 | SHIP | Pass | test_layout (first screen, 10 sizes, 100 and 150 percent) 760 checks, 0 failures; test_fold.gd (board and primary controls fully visible at 100 percent; at least 40 percent of the board visible at 150 percent) 90 checks, 0 failures. |
| U6 | SHIP | Pass | Every screen has a way back: Menu opens the stage list, Settings and How to play, and each has Back (test_scene navigation). |
| U7 | HIT | Fail | Settings take two taps (Menu, then Settings) from the game screen; not one. |
| U8 | HIT | Pending | Owner copy review. |
| X1 | SHIP | Pass | Shapes, labels and the steadiness number carry meaning, not colour alone. Colour-blind simulation not run. |
| X2 | SHIP | Pass | Every action is a single tap or press; no drag or swipe is required. |
| X3 | SHIP | Pass (names); Blocked (AT) | accessibility_name set on every button and the board (test_scene). VoiceOver and TalkBack not run: no device. |
| X4 | HIT | Fail | Text size 100, 125 and 150 percent and reduce motion are built. The 7:1 high-contrast option is not. |
| X5 | HIT | Pending | Needs adults 40+ sessions (docs/playtest.md). |
| S1 | SHIP | Pass | No audio at all; fully playable. |
| S2 | HIT | Fail | No sound. |
| S3 | HIT | Fail | No haptics. |
| P1 | SHIP | Pass | Saves on each action, on pause and on focus loss; corrupt or wrong-typed files fall back cleanly (test_progress). |
| P2 | HIT | Pass | Stage select shows Won, Open and Locked for each stage (60). |
| P3 | HIT | Fail | No daily mode. |
| P4 | HIT | Fail | No milestones. |
| P5 | SHIP | Pass | No ads, streaks, timers for reward or purchases. |
| M1 | SHIP | n/a | Free; no monetisation. |
| M2 | SHIP | n/a | Free; no monetisation. |
| M3 | HIT | n/a | Free; no monetisation. |
| T1 | SHIP | Blocked | Device launch time not measured. |
| T2 | SHIP | Fail | No profiler capture. |
| T3 | SHIP | Fail | All headless tests exit 0; the 30-minute monkey test was not run. |
| T4 | SHIP | Pass | Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | Pass | Every tests/test_*.gd exits 0 with no SCRIPT ERROR or ERROR lines (see the final run in the report). |
| T6 | SHIP | Blocked | No physical iPhone or Android device available to this worker. |
| T7 | HIT | Fail | No export measured; web preset only. |
| Z1 | SHIP | Pass | en-US is the only listed locale (docs/store/en-US.json). |
| Z2 | SHIP | Pass | Store text says sixty stages, matching STAGE_COUNT. |
| Z3 | HIT | Fail | No native review; no translations. |
| Z4 | HIT | Fail | Strings are in copy.gd and the scripts, not string tables; no pseudo-locale test. |
| O1 | SHIP | Fail | No icon built. |
| O2 | SHIP | Pending | Screenshots captured on desktop (docs/screenshots); store set needs device or simulator captures. |
| O3 | SHIP | Pass | Store copy describes the game and makes no benefit claims (docs/store/en-US.json). |
| O4 | HIT | Fail | Draft terms only; no keyword-demand evidence. |
| O5 | HIT | Fail | No preview video. |
| O6 | HIT | Fail | No store tests. |
| R1 | SHIP | Fail | Home screen shows "Research prototype. Not validated with adults aged 40+." This is deliberate for playtesting and must be removed before any store build. |
| R2 | SHIP | Fail | Review notes not written. |
| R3 | SHIP | Pending | Portfolio review pending; this game has its own mechanic and content. |
| R4 | SHIP | Unknown — pending: owner to enter the telemetry answers in both consoles | Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Pending | Owner questionnaire. |
| R6 | SHIP | Pending | Owner declarations. |
| E1 | HIT | Pending | no game-specific event-funnel analytics; store analytics not yet live.  |
| E2 | HIT | Fail | No event list. |
| E3 | HIT | Fail | Retention targets not written in the decision log. |
| Q1 | SHIP | Fail | Not run: needs someone other than the builder. |
| Q2 | HIT | Pending | Needs adults 40+ (docs/playtest.md). |
| Q3 | HIT | Pending | Depends on Q2. |
| §19 | HIT | Pending | Needs launch data. Nothing measured. |
