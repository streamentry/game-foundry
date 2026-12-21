# Game QA Master Checklist: Pneuma (MM-003)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

One checklist every Game Foundry game must pass before release, and the evidence that tells us whether it is becoming a hit. It applies to our puzzle, word, card and board games for adults 40+ (see `AGENTS.md`), and works for any casual mobile game.

## Pneuma status

Each row has a Pneuma status and the evidence that proves it. `Pass` means a test, file or screenshot shows it. `Pending` and `Blocked` mean a human session or a device is still needed. Nothing here is a release approval: the store entry is `draft — not release approved`.

## Read this first

- **No checklist guarantees a hit.** A hit is a market result: players find the game, enjoy it, come back, and tell others. This list removes the reasons good games fail (confusion, bugs, thin content, ugly or unreadable screens, a weak store page) and defines the measurements that prove or disprove a hit. A game that passes every **Ship gate** is *ready*; it is a *hit* only when the **Hit signals** in §19 are measured and met.
- **Every item needs evidence**, not opinion: a test result, a screenshot, a measured number, a playtest note. Mark each item `Pass`, `Fail`, or `Unknown` (never guess; `Unknown` counts as `Fail` for a Ship gate).
- **Two tiers:**
  - **[SHIP]**: must pass before store submission. One failure blocks release.
  - **[HIT]**: what separates a good game from a chart game. Aim to pass most at launch; they become required for featuring, paid acquisition or a sequel.
- Do the sections in order. A game that fails §1–§4 should not get art or store polish yet (`AGENTS.md`: simplify and test before polishing).

---

## 1. Concept and demand

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| C1 | SHIP | A real player need | One sentence states what the player gets ("a calm daily logic puzzle with one fair answer") and who it is for (adults 40+, which band). | The game's `DESIGN.md` header. | Pass: DESIGN.md opening names adults aged 40 and over; the band is unknown. |
| C2 | SHIP | Original | No copied name, art, levels, sound or trade dress; generic mechanics only. | Asset list with source or "original"; level generator in `tools/levelgen/`. | Pass: all art drawn in code (`kite_board.gd`); courses from `course_gen.gd`; names from original word lists. |
| C3 | HIT | Search demand exists | The target search term has measured volume in the launch storefront, recorded with source and date. | `docs/research/` keyword sheet; never a guess. | Unknown: no keyword-volume measurement. Counts as Fail for a ship gate. |
| C4 | HIT | Clear difference from the top 5 competitors | We name the specific thing we do better (readability, no ads, no timer, fair rules, offline) and it is visible in the first screen. | Competitor table with screenshots and dated review quotes. | Unknown: no competitor table yet. |
| C5 | HIT | Fits what 40+ players say they play for | The game delivers at least two of: fun, relaxation, mental challenge, problem solving (AARP: 86%, 79%, 78%, 74% of 50+ players cite these). No health or "brain training" claims without evidence. | Playtest notes (§18) quoting players. | Pending: needs adults 40+ (`docs/playtest.md`). |

## 2. The hook: the first 60 seconds

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| H1 | SHIP | Playing within 10 seconds of launch | No sign-up, no consent wall, no long intro. First tap is a real move on a real board. | Stopwatch on a cold start, on a device. | Blocked: stopwatch on a cold start needs a device. Blocked: no physical device or iOS Simulator (Godot 4.7.2 simulator library is x86_64-only). |
| H2 | SHIP | The goal is understood without reading a manual | 4 of 5 first-time testers can say what "solved" means after the first board. | Playtest (§18). | Pending: needs adults 40+ (playtest question on the rule). |
| H3 | SHIP | A first win inside 2 minutes | Level 1 can be solved by a newcomer in under 2 minutes; it teaches one rule only. | Playtest timings; level 1 solver effort is the lowest in the game. | Pending: level 1 is flown by a steady rhythm in `test_levels.gd`; newcomer time needs adults 40+. |
| H4 | HIT | An "aha" moment in the first 3 levels | Level 2 or 3 asks the player to use the rule in a way level 1 did not show. | Designer note per level; tester reaction. | Pending: no designer note yet on the first three courses. |
| H5 | HIT | The first win feels great | Solving triggers a distinct, satisfying response (motion, color, sound, haptic) within 100 ms. | Screen recording; §6. | Pass (2026-12-05): a clear blooms three rings from the kite, stamps CLEARED and sends a three-pulse vibration (`test_bloom.gd`, `test_wiring.gd`); felt on a device: not run. |
| H6 | HIT | A reason to tap "next" | After the first win the next board is one tap away and visibly a little different (new size, new twist, new picture). | Screen recording of level 1 → 2. | Pass (2026-12-05): a Next course button appears after a clear; before this run the checklist claimed one that did not exist (`test_wiring.gd`). |
| H7 | HIT | Tutorial measured as a funnel | Every teaching step logs an event so drop-off per step can be seen (GameAnalytics, Unity FTUE guidance). | Analytics plan (§17). | n/a: no game-specific event-funnel analytics by design (offline, no third-party analytics SDK).  |

## 3. Core loop and gameplay

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| G1 | SHIP | One clear loop | Read board → decide → act → instant feedback → solve → next. Each step is visible on screen. | `DESIGN.md` loop diagram matches the build. | Pass: press, lift, gate, clear or lose, restart or next (`test_scene.gd`; DESIGN.md loop). |
| G2 | SHIP | Rules are correct and complete | Pure, UI-free rules with tests; every reachable state is handled; no soft-lock. | `tests/test_rules.gd` passes headless. | Pass: pure rules; `test_rules.gd` 97 checks, 0 failures. |
| G3 | SHIP | Fair: solvable by reasoning | Logic puzzles have exactly one solution reachable without guessing; other puzzles are provably solvable. | Exhaustive solver per level (§4 L2). | Pass: every course is finished by a steady rhythm at Normal and Slow (`test_levels.gd`). Not an exhaustive solver; courses are flown, not solved. |
| G4 | SHIP | Mistakes are cheap | Undo and restart are always available; no move is irreversible without warning. | Scene test: random move, undo, compare full state hash (1,000×). | Pass: Restart course and Previous course always work; no move is irreversible (`test_scene.gd`). |
| G5 | SHIP | A valid answer is never marked wrong | Grader accepts every answer that satisfies the rules, not only the authored one. | Test that builds an alternative valid answer and expects acceptance. | n/a: no answer grader. |
| G6 | HIT | Depth over time | New mechanics or twists keep arriving: introduce → test → combine (one new idea every 8–12 levels). | Level plan in `DESIGN.md`. | Pass: crosswinds from course 16 and new rhythms by course index; README ramp table. |
| G7 | HIT | Session fits real life | A typical board takes 1–5 minutes; the game can be left and resumed mid-board without loss. | Playtest timings; kill-app test resumes exact state. | Partial: a lost or paused run resumes after restart (`test_scene.gd`, `test_progress.gd`); session length needs playtest timings. |
| G8 | HIT | Optional help that does not spoil | A hint reveals one next deduction, not the answer; using it is never punished harshly. | Hint test per level. | Pass: a hint asks a question after two losses and is plainer after four (`test_onboarding.gd`); it gives no rhythm numbers. |

## 4. Levels and content

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| L1 | SHIP | Enough levels at launch | **At least 60 levels** (never fewer than 50). **[HIT] 100+ levels**, or 60 plus a daily/endless mode. Mature puzzle hits carry 1,000–2,000+ levels; launch with a runway, then grow. | `COUNT` in the level factory; `test_levels.gd` asserts it. | Pass: 60 courses; `test_levels.gd` asserts `COUNT == 60` and checks every one. |
| L2 | SHIP | Every level verified | Generator proves each level valid; logic levels have exactly one solution (exhaustive solver, also re-checked by the game's own solver in tests). | `tools/levelgen/<slug>.py` output; `test_levels.gd`, `test_rules.gd`. | Pass for flyability: each course has a steady rhythm that finishes it (`test_levels.gd`). No exhaustive solver: not a logic puzzle. |
| L3 | SHIP | No duplicates | No two levels equal under rotation, reflection or relabeling. | Symmetry check in `test_levels.gd`. | n/a: no symmetry check applies to flown courses; names are unique (`test_levels.gd`). |
| L4 | SHIP | Smooth difficulty ramp | Levels ordered by measured solver effort; no level is much harder than the next 5; board size grows in steps. | Effort curve printed by the generator; spot-check plot. | Pass (measured): gap narrows 9.85 to 8.00 and best margin 1.96 to 0.85 across six buckets; asserted in `test_levels.gd`. |
| L5 | SHIP | Teach before testing | Each new rule appears first where failure is cheap and alone, then under pressure, then combined. | Level plan; first appearance of each mechanic listed. | Pending: teaching order needs playtest. |
| L6 | HIT | Rest beats | Every 8–10 levels, one easier "breather" level with a reward feel (a picture, a new theme, a milestone). | Level plan. | Fail: no designed breather course after the first two wide courses. |
| L7 | HIT | Content runway | At least 10 hours of play for a player who plays 15 minutes a day, before content runs out. | Median solve time × level count. | Fail: 60 courses of roughly 30 to 90 seconds of flight is far short of 10 hours. |
| L8 | HIT | Content pipeline | A tested generator can add 20+ new verified levels per month without code changes. | Generator run with a new seed range. | Pass: generator is deterministic from the level index; more courses need only a new COUNT. |
| L9 | HIT | Names and themes delight | Each level has a short, distinct, tasteful name; themed packs (garden, harbor, winter) give a sense of journey. | Level list review. | Pending: names need copy review. |
| L10 | HIT | Word content is common and clean | Word games use only everyday, inoffensive words; filler letters never spell offensive words in any direction; no word overused (cap reuse). | Curated word list in generator; blocklist scan; reuse count test. | n/a: no word content. |

## 5. Difficulty and fairness

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| D1 | SHIP | No luck-based failure in logic games | Outcome depends on reasoning, not random draws or reflexes. | Rules review. | Partial: the gust seed is random per flight; steady rhythms are checked on seeds 1 and 2 only. |
| D2 | SHIP | No timers by default | Timers, if any, are optional and off by default. | Settings screen. | Pass: no timers. |
| D3 | HIT | Measured completion curve | ≥ 90% of players who start level 1 finish it; no single level loses > 10% of players who reach it. | Analytics funnel per level (§17). | Pending: needs playtest data and analytics (none built). |
| D4 | HIT | Challenge without humiliation | Error feedback is calm and specific ("two stars touch"), never mocking or loud. | Copy review. | Pass: status and crash text is calm and specific (`copy.gd`, `main.gd`). |

## 6. Game feel and animation

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| F1 | SHIP | Every tap answers | Visible response within 100 ms on every input (press state, scale pop or highlight). | Screen recording at 60 fps. | Pass: a press shows the Lift arrow, a thicker outline and new button text on the next frame (`test_scene.gd`). |
| F2 | SHIP | Animation never blocks input | Inputs during animations are queued or ignored, never lost or applied mid-resolution; nothing longer than about 0.3 s gates a move. | Scene test that taps during animation. | Pass: no animation gates input. |
| F3 | SHIP | Reduce motion | A setting turns off shakes, bursts and large movement; the game stays fully playable. | Motion test with the setting on. | Pass: Reduce motion stills the guide ring; the game has no shake or tween. |
| F4 | SHIP | Effects return to rest | Every tween ends at its exact rest value; no drift, no stuck scale. | `test_motion.gd`. | Pass (2026-12-05): bloom rings end at their exact rest values (radius max, alpha 0) by 0.9 s (`test_bloom.gd`). |
| F5 | HIT | Proportional juice | Small actions get small feedback; solving gets the biggest moment (motion + color + sound + haptic). Bright flashes stay at or below 3 per second (WCAG 2.3.1). | Feedback tier table in `DESIGN.md`. | n/a: no juice layer; the kite's motion is the feedback. |
| F6 | HIT | Easing everywhere | Movement uses ease-out or overshoot, never linear snaps. | Code review of tweens. | Pass: kite speed eases toward its target (`kinematics.gd`, ACCEL). |

## 7. Art and visual identity

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| A1 | SHIP | One coherent style | Palette, type and shapes come from the game's `DESIGN.md` tokens; no stray default colors or fonts. | Screenshot review against tokens. | Pass: colours and sizes from `palette.gd` and `theme_builder.gd`. |
| A2 | SHIP | Board reads at a glance | Cell states (empty, marked, filled, error, solved) are distinct by shape or symbol, not color alone. | Grayscale screenshot test. | Pending: grayscale capture not made; cues are shape based (tick, cross, outline, arrow). |
| A3 | SHIP | Original, rights-clear assets | Every asset is original or licensed, with a record. | Asset register. | Pass: original; no imported art, sound or fonts. |
| A4 | HIT | Distinctive, not template | Passes the anti-template check: hierarchy by scale, intentional spacing, depth or texture, a point of view; would look real in a store screenshot. | Design review with screenshots. | Pending: design review with `docs/screenshots/`. |
| A5 | HIT | Adult, not "senior" | Mature and calm; no infantilizing visuals or aging stereotypes (`AGENTS.md`). | Design review; tester comments. | Pending: tester comments needed. |
| A6 | HIT | Visual reward | Solving reveals something worth seeing (a picture, a lit scene, a color bloom). | Screen recording. | Partial (2026-12-05): rings, pennants and a CLEARED stamp; not a picture or scene reveal. |

## 8. UI, layout and readability

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| U1 | SHIP | Safe area respected | Nothing important under the notch, Dynamic Island, rounded corners or home indicator; background may bleed. | `test_safe_area.gd` + screenshots on a notched device. | Blocked: no notched device. SafeArea is attached (`safe_area.gd`); insets are zero on desktop. |
| U2 | SHIP | Text ≥ 16 px (canvas units at 414 px width) everywhere | All labels, clues and digits are 16 px or larger; key text 18 px+. | Font-size grep; screenshots. | Pass: body text 22 px and small 18 px at 100 percent (`test_layout.gd` checks at least 16 px). |
| U3 | SHIP | Touch targets ≥ 44 pt | Every interactive element is at least 44 × 44 pt, with spacing so neighbors are not hit by mistake. | Layout test; cell size printed per board size. | Pass: buttons are at least 56 px tall with spacing (`test_layout.gd`, `test_views.gd`). |
| U4 | SHIP | Contrast | Text and key symbols ≥ 4.5:1 against their background (3:1 for large text and icons). | Contrast script on the palette. | Pass: all 7 text pairs at least 4.5:1 (`test_contrast.gd`). |
| U5 | SHIP | Works at every size we ship | No clipping or overlap at 375×667, 414×896, largest iPhone, and (if supported) iPad and landscape; 150% system text if supported. | Size-sweep screenshots. | Pass: first screen at 10 sizes and 100 and 150 percent (`test_layout.gd`); play controls and board fully on screen at 100 percent at all 10 sizes with no scroll (`test_fold.gd`); all screens at 3 phone sizes (`test_views.gd`). |
| U6 | SHIP | Always a way back | Every screen has an obvious back/close; progress is never lost by leaving. | Click-path review. | Pass: navigation row on every screen; progress saved on leaving. |
| U7 | HIT | Settings are visible | Text size, contrast, reduce motion, sound and haptics are reachable in one tap from the game screen. | Screenshot. | Pass: Settings is one tap from the navigation row; text size is there. |
| U8 | HIT | Plain language | UI text readable at a lower-secondary level (Xbox XAG guidance); no jargon. | Copy review. | Pending: plain-language copy review. |

## 9. Accessibility (adults 40+)

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| X1 | SHIP | Never color-only | Every color cue also has a symbol, number, pattern or label. | Grayscale and color-blind simulation screenshots. | Pass: colour is never the only cue (tick, cross, outline, arrow, words). |
| X2 | SHIP | No fast gestures required | Every action works with a single tap; drag or swipe is optional. | Play-through using taps only. | Pass: one press or hold; no swipe or fast gesture needed (`test_scene.gd`). |
| X3 | SHIP | Screen reader labels | Interactive controls expose names (VoiceOver/TalkBack); board cells announce row, column and state. | Accessibility inspector pass. | Blocked: accessible names are set on the board and buttons (`test_layout.gd`); VoiceOver and TalkBack not run. Blocked: no device. |
| X4 | HIT | Adjustable presentation | Larger text option, high-contrast option (target 7:1), and reduce motion. Older players benefit most from personalization over one fixed design. | Settings test. | Pass: text 100, 125 and 150 percent; Reduce motion stills the guide ring and removes the kite halo, and the outcome is identical (`test_scene.gd`). |
| X5 | HIT | Tested with 40+ players | Sessions with adults in the target age bands (40–49, 50–64, 65+) recorded per §18. | Playtest file. | Pending: needs adults 40+ (`docs/playtest.md`). |

## 10. Audio and haptics

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| S1 | SHIP | Silent by choice | Separate sound and haptics toggles; game is fully playable muted. | Settings test. | Pass: no sound at all; fully playable. |
| S2 | HIT | Sound that rewards | Soft, original sounds for place, clear, error and solve; the solve sound is the most satisfying. No sound plays on launch without a tap. | Audio review. | Fail: no sound. |
| S3 | HIT | Haptics | Light haptic on placement and a distinct one on solve (iOS/Android), toggleable. | Device test. | Partial (2026-12-05): gate, clear and crash pulses with a Vibration toggle (`test_haptics.gd`); not run on a device. |

## 11. Progression and retention design

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| P1 | SHIP | Progress is safe | Progress saves after every move; survives app kill, update and low storage; corrupted saves reset cleanly with a message. | Save tests incl. corrupted file. | Partial: saves after each ended run, every 2 s during a run and on leaving; corrupt saves reset silently (no message yet). |
| P2 | HIT | Visible journey | The player sees how far they have come and what is next (map, chapter, collection). | Screenshot. | Pass: course select shows Cleared, Open and Locked (`test_scene.gd`). |
| P3 | HIT | A reason to return tomorrow | A daily puzzle or daily set, with gentle streaks that forgive a missed day. | Feature test. | Partial (2026-12-05): no daily mode; each course keeps the lowest Air peak as something to try again (`test_records.gd`). |
| P4 | HIT | Milestones | Rewards at 10, 25, 50, 100 levels (new theme, picture, badge). | Level plan. | Pass (2026-12-05): milestones at 10, 25, 50 and 60 courses cleared (`test_records.gd`, `test_wiring.gd`). |
| P5 | SHIP | No dark patterns | No fake urgency, guilt messages, loot boxes, or punishing streak resets. | Copy and design review. | Pass: no streaks, timers, urgency or rewards. |

## 12. Monetization (when added)

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| M1 | SHIP | Honest and declared | Whatever model is used is shown on the store page and matches the privacy and data-safety answers. | Store listing vs build. | n/a: free; no ads, no purchases. |
| M2 | SHIP | Fair | No pay-to-progress walls in the core path; ads (if any) never interrupt a board in progress and never auto-play sound. | Click-path review. | Pass: no paywall and no ads. |
| M3 | HIT | One-time "remove ads / unlock all" option if ads exist | A clear one-time purchase; restore purchases works. | Purchase test in sandbox. | n/a: no ads or purchase. |

## 13. Technical quality and performance

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| T1 | SHIP | Launch to playable < 3 s | Cold start on a mid-range device reaches the board in under 3 seconds. | Device timing. | Blocked: device timing. Blocked: no physical device or iOS Simulator (Godot 4.7.2 simulator library is x86_64-only). |
| T2 | SHIP | Smooth | 60 fps during play and animation on a mid-range phone; no frame over 50 ms on input. | Profiler capture. | Pending: profiler not run. |
| T3 | SHIP | Crash-free | 0 crashes in the full test run and in a 30-minute monkey test; store target ≥ 99.5% crash-free sessions after launch. | Test logs; store vitals. | Partial: headless tests exit 0 with no errors; 30-minute monkey test not run. |
| T4 | SHIP | Offline | Fully playable in airplane mode. | Device test. | Unknown — pending: airplane-mode device test. Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | All tests pass headless | Every `tests/test_*.gd` exits 0 with no `SCRIPT ERROR`/`ERROR:` lines. | CI or `tests_all.log`. | Pass: all 8 test scripts exit 0 with no SCRIPT ERROR or ERROR lines (README). |
| T6 | SHIP | Real device check | Launch, play, solve, background, resume on at least one real iPhone and one real Android phone. | Device notes with OS versions. | Blocked: no physical device or iOS Simulator. |
| T7 | HIT | Small and frugal | Download under 150 MB; no noticeable battery drain or heat in a 30-minute session. | Build size; device test. | Pending: build size not measured; web export not run. |

## 14. Localization

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| Z1 | SHIP | Store copy in all target locales | Title, subtitle, description and keywords for every listed locale, within store limits. | `check_i18n.py` reports 0 problems. | Pending: English master only; no translations. |
| Z2 | SHIP | Copy matches the build | Store text states the current level count, board sizes and modes; no stale numbers. | Grep for old counts; compare to `COUNT`. | Pass: store copy says 60 courses, matching `Courses.COUNT`. |
| Z3 | HIT | Native review for top markets | At least the launch market plus the next two markets reviewed by a native speaker. | Review record per locale. | Pending: no translations. |
| Z4 | HIT | In-game text localized | UI strings in string tables; layouts grow for 30% longer text. | Pseudo-locale screenshot. | Pending: pseudo-locale not run (layouts already fit at 150 percent). |

## 15. Store page and discoverability (ASO)

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| O1 | SHIP | Icon reads at 60 px | Recognizable at small size, no text, distinct from the other games we publish and from top competitors. | Icon contact sheet at 60 px. | Fail: no icon made yet. |
| O2 | SHIP | Screenshots show real play | Real gameplay frames, not title art (Apple 2.3.3); the first screenshot sells the core promise in one look. | Screenshot set review. | Pending: harness captures of the first screen and the play state (`docs/screenshots/*_play.png`); no store-ready gameplay frames yet. |
| O3 | SHIP | Honest description | Says what the game is, how it plays, and what it does not do (no ads, no account) truthfully. | Copy vs build. | Pass: copy describes the controls and makes no benefit claims (`test_onboarding.gd` checks store text). |
| O4 | HIT | Keyword-targeted title and subtitle | Title or subtitle contains the target search term without stuffing. | ASO sheet. | Pending: no keyword sheet. |
| O5 | HIT | Preview video | 15–30 s video of real play, first 3 seconds show a solve. Test it: video does not always win. | Product Page Optimization test. | Pending: no preview video. |
| O6 | HIT | Tested conversion | Icon and first screenshot A/B tested (Apple Product Page Optimization, Play store listing experiments). Game page conversion benchmarks vary widely (about 1% to 5%); beat our own baseline. | Test results. | Pending: no store tests. |

## 16. Store policy and compliance

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| R1 | SHIP | Complete, not a demo (Apple 2.1) | No placeholder, "prototype", "test" or developer notes visible to players; all features work. | Text grep for "prototype", "TODO", "test", "debug" in player-facing strings; full play-through. | Pass: `copy.gd` player text has no prototype, TODO or test wording (`test_onboarding.gd`). |
| R2 | SHIP | Review notes ready | App Review notes cover purpose, audience, how to play, external services, regional differences; a physical-device screen recording is attached when requested. | `review_notes.py` output; recording link. | Pending: review notes not written. |
| R3 | SHIP | Not spam (Apple 4.3) | Each app is a distinct product with its own mechanic, content and design, not a reskin; similar games are bundled rather than shipped as many near-copies. | Portfolio review before submission. | Pending: portfolio review by the owner. |
| R4 | SHIP | Privacy answers true | App Privacy / Data safety match what the binary does; privacy policy URL live. | Network audit of the build. | Unknown — pending: owner to enter the telemetry answers in both consoles. Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Ratings and audience | Age rating questionnaire answered; target audience declared; no child-directed claims unless designed for it. | Store console record. | Pending: owner declaration. |
| R6 | SHIP | Owner declarations | Trader status, export compliance, content rights done by the account owner. | Console record. | Pending: owner declarations. |

## 17. Analytics and experiment readiness

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| E1 | HIT | Privacy-respecting measurement | Store-provided analytics (App Store Connect, Play Console) reviewed weekly; any in-app analytics is disclosed, consented where required, and minimal. | Privacy review. | n/a: no game-specific event-funnel analytics; no user content is sent.  |
| E2 | HIT | Key events defined | First launch, level start, level solve, level quit, hint, daily play. | Event list in `DESIGN.md`. | Pass (2026-12-05): event names listed in DESIGN.md; no user content is sent.  |
| E3 | HIT | Retention targets written before launch | Numeric D1, D7, D30 targets recorded in the decision log before data arrives (`AGENTS.md`). | Decision log entry. | Pending: retention targets not yet written in the decision log. |

## 18. Playtest evidence

| ID | Tier | Criterion | Pass when | Verify by Pneuma status and evidence |
|---|---|---|---|---|---|
| Q1 | SHIP | Internal play-through | Someone other than the builder plays levels 1–10 and 3 random later levels on a device and reports confusion points. | Notes file. | Pending: internal play-through not done. |
| Q2 | HIT | 5 adults 40+, unguided | 5 testers from the target bands play 15 minutes with no help; record time-to-first-solve, where they got stuck, what they said, whether they would play again (4 of 5 yes). | `docs/qa/<slug>-playtest-<date>.md`. | Pending: needs adults 40+ (`docs/playtest.md`). |
| Q3 | HIT | Fixes re-tested | Every issue found by ≥ 2 testers is fixed and re-tested. | Issue list with status. | Pending: no issues yet. |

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

## Current status (Pneuma, 2026-11-29)

- **Passing with evidence:** headless tests (9 scripts, exit 0, no errors); pure rules; 60 deterministic courses; progress with migration and resume; text scale to 150 percent; layout at 10 sizes; play screen fits without scrolling at 100 percent on all 10 sizes; contrast of every text pair; touch that never scrolls the page; onboarding that hides the rule; store copy without benefit claims.
- **Failing or unknown:** no sound or haptics; no reward moment on solve; no daily mode, milestones or analytics; no icon, keyword sheet or store media; no real device, notch, VoiceOver or profiler check; no playtest with adults aged 40 and over.
- **Ship status:** not ready. See `docs/playtest.md` for the first session plan; the playtest has not been run.

## Sources

- AARP, gamers 50+ studies (2023 and 2026): https://www.aarp.org/research/topics/technology/info-2023/2023-gamers-50-plus.html and https://www.aarp.org/press/releases/2026-10-22-aarp-gaming-study/
- Retention benchmarks: GameAnalytics 2026 benchmarks via https://gamedevreports.substack.com/p/gameanalytics-mobile-and-pc-game ; Segwise genre table https://segwise.ai/blog/mobile-gaming-app-user-retention-strategies ; Playio https://blog.playio.co/d1-d7-d30-retention-benchmarks-2026 ; Game Growth Advisor https://gamegrowthadvisor.com/blog/2026-03-17-mobile-game-kpis-benchmarks-2026/
- First-time user experience: GameAnalytics https://gameanalytics.com/blog/tips-for-a-great-first-time-user-experience-ftue-in-f2p-games ; Unity https://unity.com/how-to/10-first-time-user-experience-tips-games ; Apple onboarding for games https://developer.apple.com/app-store/onboarding-for-games/
- Accessibility: Game Accessibility Guidelines https://gameaccessibilityguidelines.com/ ; Xbox Accessibility Guidelines https://learn.microsoft.com/gaming/accessibility/guidelines ; Unity accessibility basics https://unity.com/blog/video-game-accessibility-basics ; seniors' mobile UI study https://arxiv.org/abs/2504.12690 ; JMIR Serious Games 2021 guidelines for adults 50+ https://games.jmir.org/2021/2/e24449
- Store pages: Apple Product Page Optimization https://developer.apple.com/app-store/product-page-optimization ; GameAnalytics store page essentials https://www.gameanalytics.com/blog/5-essentials-top-performing-game-app-store-page ; AppTweak conversion guide https://www.apptweak.com/en/aso-blog/app-store-conversion-rate
- Store policy: Apple App Review Guidelines https://developer.apple.com/app-store/review/guidelines/ ; June 2026 tightening of 4.3 https://9to5mac.com/2026/06/09/apple-tightens-app-review-guidelines/
- Content scale: live ops trends in mobile puzzle https://naavik.co/digest/live-ops-trends-powering-mobile-puzzle/ ; level design for mobile puzzle games https://gamedeveloper.com/design/the-player-s-progress-designing-levels-for-mobile-puzzle-games
- Studio skills used: `gamedev:puzzle`, `gamedev:level-design`, `gamedev:game-ui-ux`, `gamedev:game-feel`.
