# Ripples (MM-007): game QA master checklist

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../../docs/TELEMETRY.md).

Copied from the repository's `docs/game-qa-master-checklist.md` and filled for this game. The last column gives this game's status and the evidence: a passing test or file, `Fail`, `n/a`, `Pending: needs adults 40+`, or `Blocked: ...` for device items. Nothing here is a playtest result; Ripples has had no player sessions.

Verification for this file: `tests/test_rules.gd`, `tests/test_levels.gd`, `tests/test_progress.gd`, `tests/test_scene.gd`, `tests/test_layout.gd`, `tests/test_fold.gd`, `tests/test_contrast.gd` (see README.md for the exact summary lines).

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

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| C1 | SHIP | A real player need | One sentence states what the player gets ("a calm daily logic puzzle with one fair answer") and who it is for (adults 40+, which band). | The game's `DESIGN.md` header. | Pass: DESIGN.md header names the player and the audience (adults 40+; age band not validated). |
| C2 | SHIP | Original | No copied name, art, levels, sound or trade dress; generic mechanics only. | Asset list with source or "original"; level generator in `tools/levelgen/`. | Pass: original names, titles and text (scripts/karma_generator.gd, scripts/copy.gd); no art or sound files. |
| C3 | HIT | Search demand exists | The target search term has measured volume in the launch storefront, recorded with source and date. | `docs/research/` keyword sheet; never a guess. | Pending: needs keyword research; no demand evidence recorded. |
| C4 | HIT | Clear difference from the top 5 competitors | We name the specific thing we do better (readability, no ads, no timer, fair rules, offline) and it is visible in the first screen. | Competitor table with screenshots and dated review quotes. | Pending: needs a competitor table and adult testers. |
| C5 | HIT | Fits what 40+ players say they play for | The game delivers at least two of: fun, relaxation, mental challenge, problem solving (AARP: 86%, 79%, 78%, 74% of 50+ players cite these). No health or "brain training" claims without evidence. | Playtest notes (§18) quoting players. | Pending: needs adults 40+ (docs/playtest.md, not run). |

## 2. The hook: the first 60 seconds

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| H1 | SHIP | Playing within 10 seconds of launch | No sign-up, no consent wall, no long intro. First tap is a real move on a real board. | Stopwatch on a cold start, on a device. | Pass: no sign-up or consent wall; a short How-to pages then the square. Stopwatch on a device: blocked (no physical device or iOS Simulator). |
| H2 | SHIP | The goal is understood without reading a manual | 4 of 5 first-time testers can say what "solved" means after the first board. | Playtest (§18). | Pending: needs adults 40+ (docs/playtest.md). |
| H3 | SHIP | A first win inside 2 minutes | Level 1 can be solved by a newcomer in under 2 minutes; it teaches one rule only. | Playtest timings; level 1 solver effort is the lowest in the game. | Pending: needs playtest timings. |
| H4 | HIT | An "aha" moment in the first 3 levels | Level 2 or 3 asks the player to use the rule in a way level 1 did not show. | Designer note per level; tester reaction. | Partial: the family changes from the first generated scene; no aha moment tested with players. |
| H5 | HIT | The first win feels great | Solving triggers a distinct, satisfying response (motion, color, sound, haptic) within 100 ms. | Screen recording; §6. | Fail: solving shows text only; no motion, sound or haptics. |
| H6 | HIT | A reason to tap "next" | After the first win the next board is one tap away and visibly a little different (new size, new twist, new picture). | Screen recording of level 1 → 2. | Fail: the next scene is two taps away (Menu, then Scenes). |
| H7 | HIT | Tutorial measured as a funnel | Every teaching step logs an event so drop-off per step can be seen (GameAnalytics, Unity FTUE guidance). | Analytics plan (§17). | Fail: no game-specific event-funnel analytics (not built). |

## 3. Core loop and gameplay

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| G1 | SHIP | One clear loop | Read board → decide → act → instant feedback → solve → next. Each step is visible on screen. | `DESIGN.md` loop diagram matches the build. | Pass: Place, then Play or Step, then the end list (DESIGN.md; test_scene). |
| G2 | SHIP | Rules are correct and complete | Pure, UI-free rules with tests; every reachable state is handled; no soft-lock. | `tests/test_rules.gd` passes headless. | Pass: tests/test_rules.gd, 1455 checks, 0 failures. |
| G3 | SHIP | Fair: solvable by reasoning | Logic puzzles have exactly one solution reachable without guessing; other puzzles are provably solvable. | Exhaustive solver per level (§4 L2). | Pass: each scene has a recorded full placement, verified by tests/test_rules.gd and tests/test_levels.gd. Exactly-one-solution is not claimed (not a logic puzzle). |
| G4 | SHIP | Mistakes are cheap | Undo and restart are always available; no move is irreversible without warning. | Scene test: random move, undo, compare full state hash (1,000×). | Pass: Restart clears the run at any time (test_scene); no step is irreversible. |
| G5 | SHIP | A valid answer is never marked wrong | Grader accepts every answer that satisfies the rules, not only the authored one. | Test that builds an alternative valid answer and expects acceptance. | Pass: every placement that leaves 0 upset counts as full (tests/test_levels.gd enumerates them). |
| G6 | HIT | Depth over time | New mechanics or twists keep arriving: introduce → test → combine (one new idea every 8–12 levels). | Level plan in `DESIGN.md`. | Partial: four families and combined patience scenes (test_rules); no new idea after the families. |
| G7 | HIT | Session fits real life | A typical board takes 1–5 minutes; the game can be left and resumed mid-board without loss. | Playtest timings; kill-app test resumes exact state. | Pass: a run lasts 60 s; each step saves and a run resumes by replay (test_scene, test_progress). |
| G8 | HIT | Optional help that does not spoil | A hint reveals one next deduction, not the answer; using it is never punished harshly. | Hint test per level. | Pass: a hint after three unsolved runs; the first is a question, the later one points at the bump or snap and does not give the answer (test_rules, test_scene). |

## 4. Levels and content

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| L1 | SHIP | Enough levels at launch | **At least 60 levels** (never fewer than 50). **[HIT] 100+ levels**, or 60 plus a daily/endless mode. Mature puzzle hits carry 1,000–2,000+ levels; launch with a runway, then grow. | `COUNT` in the level factory; `test_levels.gd` asserts it. | Pass at the 60 minimum: 63 scenes (3 handmade, 60 generated; COUNT in karma_scenarios.gd). 100+ not built (HIT tier: fail). |
| L2 | SHIP | Every level verified | Generator proves each level valid; logic levels have exactly one solution (exhaustive solver, also re-checked by the game's own solver in tests). | `tools/levelgen/<slug>.py` output; `test_levels.gd`, `test_rules.gd`. | Pass: every scene's recorded solution is a full placement (tests/test_rules.gd, tests/test_levels.gd). Exactly-one-solution does not apply. |
| L3 | SHIP | No duplicates | No two levels equal under rotation, reflection or relabeling. | Symmetry check in `test_levels.gd`. | Fail: no duplicate or symmetry check written yet. |
| L4 | SHIP | Smooth difficulty ramp | Levels ordered by measured solver effort; no level is much harder than the next 5; board size grows in steps. | Effort curve printed by the generator; spot-check plot. | Partial: in tests, the full-share, threads and chain buckets move in the intended direction (test_levels prints them). Player-measured difficulty: pending. |
| L5 | SHIP | Teach before testing | Each new rule appears first where failure is cheap and alone, then under pressure, then combined. | Level plan; first appearance of each mechanic listed. | Partial: the four families change every scene, one mechanic each; no designed teaching sequence beyond the handmade scenes. |
| L6 | HIT | Rest beats | Every 8–10 levels, one easier "breather" level with a reward feel (a picture, a new theme, a milestone). | Level plan. | Fail: no breather levels. |
| L7 | HIT | Content runway | At least 10 hours of play for a player who plays 15 minutes a day, before content runs out. | Median solve time × level count. | Pending: median solve time not measured with players. |
| L8 | HIT | Content pipeline | A tested generator can add 20+ new verified levels per month without code changes. | Generator run with a new seed range. | Pass: tests/tool_search.gd adds verified scenes by attempt number, without editing the rules. |
| L9 | HIT | Names and themes delight | Each level has a short, distinct, tasteful name; themed packs (garden, harbor, winter) give a sense of journey. | Level list review. | Pass: names and titles from original pools; review pending. |
| L10 | HIT | Word content is common and clean | Word games use only everyday, inoffensive words; filler letters never spell offensive words in any direction; no word overused (cap reuse). | Curated word list in generator; blocklist scan; reuse count test. | n/a: not a word game. |

## 5. Difficulty and fairness

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| D1 | SHIP | No luck-based failure in logic games | Outcome depends on reasoning, not random draws or reflexes. | Rules review. | Pass: no random draws during play; the seeded generator only builds scenes. |
| D2 | SHIP | No timers by default | Timers, if any, are optional and off by default. | Settings screen. | Pass: no fail timer; the 60-second loop is the game, and Pace only changes its speed (Settings). |
| D3 | HIT | Measured completion curve | ≥ 90% of players who start level 1 finish it; no single level loses > 10% of players who reach it. | Analytics funnel per level (§17). | Pending: no game-specific event-funnel analytics; needs playtests. |
| D4 | HIT | Challenge without humiliation | Error feedback is calm and specific ("two stars touch"), never mocking or loud. | Copy review. | Pass: calm copy such as 'Not placed: ...'; no loud feedback. |

## 6. Game feel and animation

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| F1 | SHIP | Every tap answers | Visible response within 100 ms on every input (press state, scale pop or highlight). | Screen recording at 60 fps. | Pending: needs a device recording and frame timing (press states are drawn by the theme). |
| F2 | SHIP | Animation never blocks input | Inputs during animations are queued or ignored, never lost or applied mid-resolution; nothing longer than about 0.3 s gates a move. | Scene test that taps during animation. | Pass: no animation gates input; rings are decorative and never block a tap. |
| F3 | SHIP | Reduce motion | A setting turns off shakes, bursts and large movement; the game stays fully playable. | Motion test with the setting on. | Pass: reduce motion turns off snap rings and overlay fades (test_scene); the game stays playable. |
| F4 | SHIP | Effects return to rest | Every tween ends at its exact rest value; no drift, no stuck scale. | `test_motion.gd`. | Pending: no tween test; the overlay fade ends at alpha 1.0 by code. |
| F5 | HIT | Proportional juice | Small actions get small feedback; solving gets the biggest moment (motion + color + sound + haptic). Bright flashes stay at or below 3 per second (WCAG 2.3.1). | Feedback tier table in `DESIGN.md`. | Fail: no proportional feedback on solve. |
| F6 | HIT | Easing everywhere | Movement uses ease-out or overshoot, never linear snaps. | Code review of tweens. | n/a: one 0.18 s overlay fade; no movement tweens. |

## 7. Art and visual identity

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| A1 | SHIP | One coherent style | Palette, type and shapes come from the game's `DESIGN.md` tokens; no stray default colors or fonts. | Screenshot review against tokens. | Pass: tokens in scripts/palette.gd and one Theme from scripts/ui_theme.gd; no default theme. |
| A2 | SHIP | Board reads at a glance | Cell states (empty, marked, filled, error, solved) are distinct by shape or symbol, not color alone. | Grayscale screenshot test. | Pass: circle, square and triangle plus initials; a grayscale capture is still to be made. |
| A3 | SHIP | Original, rights-clear assets | Every asset is original or licensed, with a record. | Asset register. | Pass: original; no imported art or fonts (Godot default font). |
| A4 | HIT | Distinctive, not template | Passes the anti-template check: hierarchy by scale, intentional spacing, depth or texture, a point of view; would look real in a store screenshot. | Design review with screenshots. | Pending: design review of docs/screenshots by someone other than the builder. |
| A5 | HIT | Adult, not "senior" | Mature and calm; no infantilizing visuals or aging stereotypes (`AGENTS.md`). | Design review; tester comments. | Pending: design review and tester comments. |
| A6 | HIT | Visual reward | Solving reveals something worth seeing (a picture, a lit scene, a color bloom). | Screen recording. | Fail: solving has no visual reward. |

## 8. UI, layout and readability

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| U1 | SHIP | Safe area respected | Nothing important under the notch, Dynamic Island, rounded corners or home indicator; background may bleed. | `test_safe_area.gd` + screenshots on a notched device. | Pass in code: SafeArea.attach on the page. Notch check: blocked (no physical device). |
| U2 | SHIP | Text ≥ 16 px (canvas units at 414 px width) everywhere | All labels, clues and digits are 16 px or larger; key text 18 px+. | Font-size grep; screenshots. | Pass: body 22 px, small text 18 px at 100% (test_layout checks 16 px or more). |
| U3 | SHIP | Touch targets ≥ 44 pt | Every interactive element is at least 44 × 44 pt, with spacing so neighbors are not hit by mistake. | Layout test; cell size printed per board size. | Pass for buttons (48 px or more, test_layout). Fail for board cells on a 320 px phone (about 36 px); the Villager button is the 48 px route. |
| U4 | SHIP | Contrast | Text and key symbols ≥ 4.5:1 against their background (3:1 for large text and icons). | Contrast script on the palette. | Pass: tests/test_contrast.gd, 10 pairs, all at 4.5:1 or more. |
| U5 | SHIP | Works at every size we ship | No clipping or overlap at 375×667, 414×896, largest iPhone, and (if supported) iPad and landscape; 150% system text if supported. | Size-sweep screenshots. | Pass: test_layout (10 sizes at 100% and 150%), test_fold, and test_scene play-state layouts. Real devices: blocked. |
| U6 | SHIP | Always a way back | Every screen has an obvious back/close; progress is never lost by leaving. | Click-path review. | Pass: Menu on every screen; progress saves after each step. |
| U7 | HIT | Settings are visible | Text size, contrast, reduce motion, sound and haptics are reachable in one tap from the game screen. | Screenshot. | Partial: Settings is Menu, then Settings (two taps), not on the game screen. |
| U8 | HIT | Plain language | UI text readable at a lower-secondary level (Xbox XAG guidance); no jargon. | Copy review. | Pending: copy review. |

## 9. Accessibility (adults 40+)

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| X1 | SHIP | Never color-only | Every color cue also has a symbol, number, pattern or label. | Grayscale and color-blind simulation screenshots. | Pass: shape and word for mood; no colour-only cue. |
| X2 | SHIP | No fast gestures required | Every action works with a single tap; drag or swipe is optional. | Play-through using taps only. | Pass: every action is one tap; drag is never needed (test_scene touch check). |
| X3 | SHIP | Screen reader labels | Interactive controls expose names (VoiceOver/TalkBack); board cells announce row, column and state. | Accessibility inspector pass. | Partial: names set on the square, the timeline and the intention and villager buttons. VoiceOver and TalkBack: blocked (no device). |
| X4 | HIT | Adjustable presentation | Larger text option, high-contrast option (target 7:1), and reduce motion. Older players benefit most from personalization over one fixed design. | Settings test. | Partial: text size 100, 125 and 150% and reduce motion. High-contrast option not built. |
| X5 | HIT | Tested with 40+ players | Sessions with adults in the target age bands (40–49, 50–64, 65+) recorded per §18. | Playtest file. | Pending: needs adults 40+ (docs/playtest.md, not run). |

## 10. Audio and haptics

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| S1 | SHIP | Silent by choice | Separate sound and haptics toggles; game is fully playable muted. | Settings test. | Pass: no sound at all, so fully playable. |
| S2 | HIT | Sound that rewards | Soft, original sounds for place, clear, error and solve; the solve sound is the most satisfying. No sound plays on launch without a tap. | Audio review. | Fail: no sound (not built). |
| S3 | HIT | Haptics | Light haptic on placement and a distinct one on solve (iOS/Android), toggleable. | Device test. | Fail: no haptics (not built). |

## 11. Progression and retention design

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| P1 | SHIP | Progress is safe | Progress saves after every move; survives app kill, update and low storage; corrupted saves reset cleanly with a message. | Save tests incl. corrupted file. | Pass: saves after each change; corrupt or wrong-typed saves reset to defaults (test_progress). |
| P2 | HIT | Visible journey | The player sees how far they have come and what is next (map, chapter, collection). | Screenshot. | Pass: the scene list shows Solved, Open or Locked for every scene (test_scene). |
| P3 | HIT | A reason to return tomorrow | A daily puzzle or daily set, with gentle streaks that forgive a missed day. | Feature test. | Fail: no daily scene. |
| P4 | HIT | Milestones | Rewards at 10, 25, 50, 100 levels (new theme, picture, badge). | Level plan. | Fail: no milestones. |
| P5 | SHIP | No dark patterns | No fake urgency, guilt messages, loot boxes, or punishing streak resets. | Copy and design review. | Pass: no urgency, streak, purchase or penalty. |

## 12. Monetization (when added)

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| M1 | SHIP | Honest and declared | Whatever model is used is shown on the store page and matches the privacy and data-safety answers. | Store listing vs build. | n/a: free, no purchases; store copy says so. |
| M2 | SHIP | Fair | No pay-to-progress walls in the core path; ads (if any) never interrupt a board in progress and never auto-play sound. | Click-path review. | n/a: no monetization. |
| M3 | HIT | One-time "remove ads / unlock all" option if ads exist | A clear one-time purchase; restore purchases works. | Purchase test in sandbox. | n/a: no monetization. |

## 13. Technical quality and performance

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| T1 | SHIP | Launch to playable < 3 s | Cold start on a mid-range device reaches the board in under 3 seconds. | Device timing. | Blocked: no physical device or iOS Simulator (Godot 4.7.2 simulator library is x86_64-only). |
| T2 | SHIP | Smooth | 60 fps during play and animation on a mid-range phone; no frame over 50 ms on input. | Profiler capture. | Blocked: no device profiler capture. |
| T3 | SHIP | Crash-free | 0 crashes in the full test run and in a 30-minute monkey test; store target ≥ 99.5% crash-free sessions after launch. | Test logs; store vitals. | Pass for the test runs (no crashes or SCRIPT ERRORs). Thirty-minute monkey test: pending. |
| T4 | SHIP | Offline | Fully playable in airplane mode. | Device test. | Unknown — pending: airplane-mode device test. Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | All tests pass headless | Every `tests/test_*.gd` exits 0 with no `SCRIPT ERROR`/`ERROR:` lines. | CI or `tests_all.log`. | Pass: all six test_*.gd scripts exit 0 headless with no SCRIPT ERROR (see the report). |
| T6 | SHIP | Real device check | Launch, play, solve, background, resume on at least one real iPhone and one real Android phone. | Device notes with OS versions. | Blocked: no physical iPhone or Android phone. |
| T7 | HIT | Small and frugal | Download under 150 MB; no noticeable battery drain or heat in a 30-minute session. | Build size; device test. | Blocked: no export built; build size not measured. |

## 14. Localization

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| Z1 | SHIP | Store copy in all target locales | Title, subtitle, description and keywords for every listed locale, within store limits. | `check_i18n.py` reports 0 problems. | Fail for other locales: en-US only (docs/store/STORE.md says 'Translations: none yet'). |
| Z2 | SHIP | Copy matches the build | Store text states the current level count, board sizes and modes; no stale numbers. | Grep for old counts; compare to `COUNT`. | Pass: the store copy says 63 scenes, matching COUNT. |
| Z3 | HIT | Native review for top markets | At least the launch market plus the next two markets reviewed by a native speaker. | Review record per locale. | Fail: no translations to review. |
| Z4 | HIT | In-game text localized | UI strings in string tables; layouts grow for 30% longer text. | Pseudo-locale screenshot. | Fail: UI strings are English in scripts/copy.gd; layouts are tested at 150% text, not in other languages. |

## 15. Store page and discoverability (ASO)

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| O1 | SHIP | Icon reads at 60 px | Recognizable at small size, no text, distinct from the other games we publish and from top competitors. | Icon contact sheet at 60 px. | Fail: no icon made. |
| O2 | SHIP | Screenshots show real play | Real gameplay frames, not title art (Apple 2.3.3); the first screenshot sells the core promise in one look. | Screenshot set review. | Pending: store screenshots not produced (docs/screenshots holds QA captures). |
| O3 | SHIP | Honest description | Says what the game is, how it plays, and what it does not do (no ads, no account) truthfully. | Copy vs build. | Pass in draft: store copy describes only what the build does. |
| O4 | HIT | Keyword-targeted title and subtitle | Title or subtitle contains the target search term without stuffing. | ASO sheet. | Fail: no keyword-demand evidence. |
| O5 | HIT | Preview video | 15–30 s video of real play, first 3 seconds show a solve. Test it: video does not always win. | Product Page Optimization test. | Fail: no preview video. |
| O6 | HIT | Tested conversion | Icon and first screenshot A/B tested (Apple Product Page Optimization, Play store listing experiments). Game page conversion benchmarks vary widely (about 1% to 5%); beat our own baseline. | Test results. | Fail: no store tests run. |

## 16. Store policy and compliance

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| R1 | SHIP | Complete, not a demo (Apple 2.1) | No placeholder, "prototype", "test" or developer notes visible to players; all features work. | Text grep for "prototype", "TODO", "test", "debug" in player-facing strings; full play-through. | Pass: no 'prototype', 'TODO' or 'debug' wording in player text (scanned). |
| R2 | SHIP | Review notes ready | App Review notes cover purpose, audience, how to play, external services, regional differences; a physical-device screen recording is attached when requested. | `review_notes.py` output; recording link. | Pending: review notes not drafted (owner). |
| R3 | SHIP | Not spam (Apple 4.3) | Each app is a distinct product with its own mechanic, content and design, not a reskin; similar games are bundled rather than shipped as many near-copies. | Portfolio review before submission. | Pending: portfolio review by the owner (several prototypes share one account). |
| R4 | SHIP | Privacy answers true | App Privacy / Data safety match what the binary does; privacy policy URL live. | Network audit of the build. | Unknown — pending: owner to enter the telemetry answers in both consoles. Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Ratings and audience | Age rating questionnaire answered; target audience declared; no child-directed claims unless designed for it. | Store console record. | Pending: owner records the age rating. |
| R6 | SHIP | Owner declarations | Trader status, export compliance, content rights done by the account owner. | Console record. | Pending: owner declarations. |

## 17. Analytics and experiment readiness

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| E1 | HIT | Privacy-respecting measurement | Store-provided analytics (App Store Connect, Play Console) reviewed weekly; any in-app analytics is disclosed, consented where required, and minimal. | Privacy review. | Pass: no game-specific event-funnel analytics present. |
| E2 | HIT | Key events defined | First launch, level start, level solve, level quit, hint, daily play. | Event list in `DESIGN.md`. | Fail: no events defined. |
| E3 | HIT | Retention targets written before launch | Numeric D1, D7, D30 targets recorded in the decision log before data arrives (`AGENTS.md`). | Decision log entry. | Pending: owner to write targets in the decision log. |

## 18. Playtest evidence

| ID | Tier | Criterion | Pass when | Verify by  Ripples (MM-007) status |
|---|---|---|---|---|---|
| Q1 | SHIP | Internal play-through | Someone other than the builder plays levels 1–10 and 3 random later levels on a device and reports confusion points. | Notes file. | Pending: no human play-through yet. |
| Q2 | HIT | 5 adults 40+, unguided | 5 testers from the target bands play 15 minutes with no help; record time-to-first-solve, where they got stuck, what they said, whether they would play again (4 of 5 yes). | `docs/qa/<slug>-playtest-<date>.md`. | Pending: needs adults 40+ (docs/playtest.md, not run). |
| Q3 | HIT | Fixes re-tested | Every issue found by ≥ 2 testers is fixed and re-tested. | Issue list with status. | n/a until Q2 runs. |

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

## Ripples (MM-007) status summary

- **Passing in the build:** test-backed items for rules, targets, twist, four solution families, the ramp direction, the intention cap as measured (56 of 63), progress, layout at 10 sizes and 100%/150% text, contrast, fold, the play-state layout and the first-run How-to fit (see the rows above).
- **Blocked on this machine:** every device item (T1, T2, T6, U1 on a notched phone, X3 with VoiceOver or TalkBack, T7 build size). The Godot 4.7.2 iOS simulator library is x86_64-only, and no physical device was used.
- **Pending: needs adults 40+:** C5, H2, X5, Q2, and the §19 hit signals. `docs/playtest.md` is written and has not been run.
- **Known fails for a "ready" verdict:** the intention cap is not met (hold back the insult fully solves 56 of 63 scenes; the 50% goal is open, and the test guards the measured 56); no sound or haptics, no solve feedback beyond text, no duplicate check (L3), no icon (O1), English only (Z1, Z3, Z4), no game-specific event-funnel analytics or retention targets (E2, E3).
- **§19 hit signals:** all pending; there is no launch data. Targets must be written in the decision log before any data arrives (E3).
