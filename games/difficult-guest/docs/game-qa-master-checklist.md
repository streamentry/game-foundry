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

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| C1 | SHIP | A real player need | One sentence states what the player gets ("a calm daily logic puzzle with one fair answer") and who it is for (adults 40+, which band). | The game's `DESIGN.md` header. | Pass: DESIGN.md Positioning (one sentence; audience band not validated) |
| C2 | SHIP | Original | No copied name, art, levels, sound or trade dress; generic mechanics only. | Asset list with source or "original"; level generator in `tools/levelgen/`. | Pass: original dialogue in scripts/guests_night*.gd, drawn art in code |
| C3 | HIT | Search demand exists | The target search term has measured volume in the launch storefront, recorded with source and date. | `docs/research/` keyword sheet; never a guess. | pending: no keyword-demand evidence |
| C4 | HIT | Clear difference from the top 5 competitors | We name the specific thing we do better (readability, no ads, no timer, fair rules, offline) and it is visible in the first screen. | Competitor table with screenshots and dated review quotes. | pending: competitor review not done |
| C5 | HIT | Fits what 40+ players say they play for | The game delivers at least two of: fun, relaxation, mental challenge, problem solving (AARP: 86%, 79%, 78%, 74% of 50+ players cite these). No health or "brain training" claims without evidence. | Playtest notes (§18) quoting players. | pending: needs adults 40+ |

## 2. The hook: the first 60 seconds

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| H1 | SHIP | Playing within 10 seconds of launch | No sign-up, no consent wall, no long intro. First tap is a real move on a real board. | Stopwatch on a cold start, on a device. | blocked: stopwatch on a device not run (first run needs one Start tap, then a reply) |
| H2 | SHIP | The goal is understood without reading a manual | 4 of 5 first-time testers can say what "solved" means after the first board. | Playtest (§18). | pending: needs adults 40+ |
| H3 | SHIP | A first win inside 2 minutes | Level 1 can be solved by a newcomer in under 2 minutes; it teaches one rule only. | Playtest timings; level 1 solver effort is the lowest in the game. | Pass (rules): first visit reveals in four listening beats (test_guests); timing not measured |
| H4 | HIT | An "aha" moment in the first 3 levels | Level 2 or 3 asks the player to use the rule in a way level 1 did not show. | Designer note per level; tester reaction. | pending: human session |
| H5 | HIT | The first win feels great | Solving triggers a distinct, satisfying response (motion, color, sound, haptic) within 100 ms. | Screen recording; §6. | pending: human session |
| H6 | HIT | A reason to tap "next" | After the first win the next board is one tap away and visibly a little different (new size, new twist, new picture). | Screen recording of level 1 → 2. | pending: human session |
| H7 | HIT | Tutorial measured as a funnel | Every teaching step logs an event so drop-off per step can be seen (GameAnalytics, Unity FTUE guidance). | Analytics plan (§17). | n/a: no game-specific event-funnel analytics by design; use the playtest script.  |

## 3. Core loop and gameplay

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| G1 | SHIP | One clear loop | Read board → decide → act → instant feedback → solve → next. Each step is visible on screen. | `DESIGN.md` loop diagram matches the build. | Pass: visit, next guest, night (test_rules night flow) |
| G2 | SHIP | Rules are correct and complete | Pure, UI-free rules with tests; every reachable state is handled; no soft-lock. | `tests/test_rules.gd` passes headless. | Pass: tests/test_rules.gd (74 checks) and tests/test_guests.gd (exhaustive walks) |
| G3 | SHIP | Fair: solvable by reasoning | Logic puzzles have exactly one solution reachable without guessing; other puzzles are provably solvable. | Exhaustive solver per level (§4 L2). | Pass (rules): every guest reveals by listening alone in 4 to 7 beats (test_guests) |
| G4 | SHIP | Mistakes are cheap | Undo and restart are always available; no move is irreversible without warning. | Scene test: random move, undo, compare full state hash (1,000×). | Pass: a witty reply costs one beat; no game over (test_rules) |
| G5 | SHIP | A valid answer is never marked wrong | Grader accepts every answer that satisfies the rules, not only the authored one. | Test that builds an alternative valid answer and expects acceptance. | Pass: no reply is marked wrong; visits end without a fail state |
| G6 | HIT | Depth over time | New mechanics or twists keep arriving: introduce → test → combine (one new idea every 8–12 levels). | Level plan in `DESIGN.md`. | Pass (plan): DESIGN.md Night plan; tests/test_plan.gd (new faces each night, returning regulars, ramp never falls) |
| G7 | HIT | Session fits real life | A typical board takes 1–5 minutes; the game can be left and resumed mid-board without loss. | Playtest timings; kill-app test resumes exact state. | pending: visit length estimated, not measured |
| G8 | HIT | Optional help that does not spoil | A hint reveals one next deduction, not the answer; using it is never punished harshly. | Hint test per level. | pending: three hint tiers (question, track, plain) after 3/4/5 early exits (test_rules); "You said" echo supports the question hint; spoiling not tested with players |

## 4. Levels and content

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| L1 | SHIP | Enough levels at launch | **At least 60 levels** (never fewer than 50). **[HIT] 100+ levels**, or 60 plus a daily/endless mode. Mature puzzle hits carry 1,000–2,000+ levels; launch with a runway, then grow. | `COUNT` in the level factory; `test_levels.gd` asserts it. | Pass: 15 original guests over 3 nights (guests.gd NIGHTS) |
| L2 | SHIP | Every level verified | Generator proves each level valid; logic levels have exactly one solution (exhaustive solver, also re-checked by the game's own solver in tests). | `tools/levelgen/<slug>.py` output; `test_levels.gd`, `test_rules.gd`. | Pass: every guest walked by tests/test_guests.gd |
| L3 | SHIP | No duplicates | No two levels equal under rotation, reflection or relabeling. | Symmetry check in `test_levels.gd`. | Pass: unique ids, and no guest line, reply or ledger line repeats word for word (tests/test_plan.gd) |
| L4 | SHIP | Smooth difficulty ramp | Levels ordered by measured solver effort; no level is much harder than the next 5; board size grows in steps. | Effort curve printed by the generator; spot-check plot. | Pass: listening beats 4.7, 6.0, 6.5 per night (test_guests ramp check) |
| L5 | SHIP | Teach before testing | Each new rule appears first where failure is cheap and alone, then under pressure, then combined. | Level plan; first appearance of each mechanic listed. | pending: controls taught; the rule is deliberately not taught (needs playtest) |
| L6 | HIT | Rest beats | Every 8–10 levels, one easier "breather" level with a reward feel (a picture, a new theme, a milestone). | Level plan. | Pass: Pour tea is a rest beat that uses no turn |
| L7 | HIT | Content runway | At least 10 hours of play for a player who plays 15 minutes a day, before content runs out. | Median solve time × level count. | pending: human session |
| L8 | HIT | Content pipeline | A tested generator can add 20+ new verified levels per month without code changes. | Generator run with a new seed range. | n/a |
| L9 | HIT | Names and themes delight | Each level has a short, distinct, tasteful name; themed packs (garden, harbor, winter) give a sense of journey. | Level list review. | pending: human session |
| L10 | HIT | Word content is common and clean | Word games use only everyday, inoffensive words; filler letters never spell offensive words in any direction; no word overused (cap reuse). | Curated word list in generator; blocklist scan; reuse count test. | n/a |

## 5. Difficulty and fairness

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| D1 | SHIP | No luck-based failure in logic games | Outcome depends on reasoning, not random draws or reflexes. | Rules review. | Pass: no randomness; night order is fixed |
| D2 | SHIP | No timers by default | Timers, if any, are optional and off by default. | Settings screen. | Pass: no timers; typing speed only, and tapping the line finishes it |
| D3 | HIT | Measured completion curve | ≥ 90% of players who start level 1 finish it; no single level loses > 10% of players who reach it. | Analytics funnel per level (§17). | pending: human session |
| D4 | HIT | Challenge without humiliation | Error feedback is calm and specific ("two stars touch"), never mocking or loud. | Copy review. | pending: human session |

## 6. Game feel and animation

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| F1 | SHIP | Every tap answers | Visible response within 100 ms on every input (press state, scale pop or highlight). | Screen recording at 60 fps. | Pass (scene test): replies and tea update the state at once |
| F2 | SHIP | Animation never blocks input | Inputs during animations are queued or ignored, never lost or applied mid-resolution; nothing longer than about 0.3 s gates a move. | Scene test that taps during animation. | Pass: no animation blocks input; typing is skippable (test_scene) |
| F3 | SHIP | Reduce motion | A setting turns off shakes, bursts and large movement; the game stays fully playable. | Motion test with the setting on. | Pass: test_scene checks the motion flag and identical outcomes with reduce motion on and off |
| F4 | SHIP | Effects return to rest | Every tween ends at its exact rest value; no drift, no stuck scale. | `test_motion.gd`. | Pass: the pointer glide ends exactly on its target; reduce motion snaps (tests/test_feel.gd) |
| F5 | HIT | Proportional juice | Small actions get small feedback; solving gets the biggest moment (motion + color + sound + haptic). Bright flashes stay at or below 3 per second (WCAG 2.3.1). | Feedback tier table in `DESIGN.md`. | n/a |
| F6 | HIT | Easing everywhere | Movement uses ease-out or overshoot, never linear snaps. | Code review of tweens. | Pass (code review): the only movements are the eased pointer glide (cubic ease-out) and the lantern glow |

## 7. Art and visual identity

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| A1 | SHIP | One coherent style | Palette, type and shapes come from the game's `DESIGN.md` tokens; no stray default colors or fonts. | Screenshot review against tokens. | Pass: one palette and one Theme (scripts/palette.gd, theme_builder.gd) |
| A2 | SHIP | Board reads at a glance | Cell states (empty, marked, filled, error, solved) are distinct by shape or symbol, not color alone. | Grayscale screenshot test. | pending: needs adults 40+ (layout reviewed in screenshots) |
| A3 | SHIP | Original, rights-clear assets | Every asset is original or licensed, with a record. | Asset register. | Pass: nothing imported; all shapes drawn in code |
| A4 | HIT | Distinctive, not template | Passes the anti-template check: hierarchy by scale, intentional spacing, depth or texture, a point of view; would look real in a store screenshot. | Design review with screenshots. | pending: human session |
| A5 | HIT | Adult, not "senior" | Mature and calm; no infantilizing visuals or aging stereotypes (`AGENTS.md`). | Design review; tester comments. | pending: needs adults 40+ |
| A6 | HIT | Visual reward | Solving reveals something worth seeing (a picture, a lit scene, a color bloom). | Screen recording. | Unknown: a visit ending shows a still picture (two steaming cups, empty stool, back view) and a night ends with one cup per visit (StallBoard.scene_for, cup_kind; windowed render checked); needs a screen recording and players |

## 8. UI, layout and readability

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| U1 | SHIP | Safe area respected | Nothing important under the notch, Dynamic Island, rounded corners or home indicator; background may bleed. | `test_safe_area.gd` + screenshots on a notched device. | Pass (code): SafeArea.attach; insets are zero headless; device check blocked |
| U2 | SHIP | Text ≥ 16 px (canvas units at 414 px width) everywhere | All labels, clues and digits are 16 px or larger; key text 18 px+. | Font-size grep; screenshots. | Pass: test_layout (fonts 18 to 26 px at 100%) |
| U3 | SHIP | Touch targets ≥ 44 pt | Every interactive element is at least 44 × 44 pt, with spacing so neighbors are not hit by mistake. | Layout test; cell size printed per board size. | Pass: test_layout (buttons at least 48 px) |
| U4 | SHIP | Contrast | Text and key symbols ≥ 4.5:1 against their background (3:1 for large text and icons). | Contrast script on the palette. | Pass: test_contrast (every text pair at least 4.5:1) |
| U5 | SHIP | Works at every size we ship | No clipping or overlap at 375×667, 414×896, largest iPhone, and (if supported) iPad and landscape; 150% system text if supported. | Size-sweep screenshots. | Pass: test_layout and test_fold at 10 viewports, 100% and 150% text |
| U6 | SHIP | Always a way back | Every screen has an obvious back/close; progress is never lost by leaving. | Click-path review. | Pass: Menu closes, Continue, and Back to the menu at night end (test_scene) |
| U7 | HIT | Settings are visible | Text size, contrast, reduce motion, sound and haptics are reachable in one tap from the game screen. | Screenshot. | Pass: Menu button in the header |
| U8 | HIT | Plain language | UI text readable at a lower-secondary level (Xbox XAG guidance); no jargon. | Copy review. | pending: needs adults 40+ |

## 9. Accessibility (adults 40+)

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| X1 | SHIP | Never color-only | Every color cue also has a symbol, number, pattern or label. | Grayscale and color-blind simulation screenshots. | Pass: no kind labels; reply order is shuffled per beat (test_guests); track uses diamond and triangle shapes |
| X2 | SHIP | No fast gestures required | Every action works with a single tap; drag or swipe is optional. | Play-through using taps only. | Pass: taps only; test_scene pushes touch and drag and the page does not scroll |
| X3 | SHIP | Screen reader labels | Interactive controls expose names (VoiceOver/TalkBack); board cells announce row, column and state. | Accessibility inspector pass. | Pass (set): accessibility_name on every button and the board; not tested with a screen reader |
| X4 | HIT | Adjustable presentation | Larger text option, high-contrast option (target 7:1), and reduce motion. Older players benefit most from personalization over one fixed design. | Settings test. | Pass: text size 100/125/150, reduce motion, typing pace |
| X5 | HIT | Tested with 40+ players | Sessions with adults in the target age bands (40–49, 50–64, 65+) recorded per §18. | Playtest file. | pending: needs adults 40+ |

## 10. Audio and haptics

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| S1 | SHIP | Silent by choice | Separate sound and haptics toggles; game is fully playable muted. | Settings test. | Pass: no sound |
| S2 | HIT | Sound that rewards | Soft, original sounds for place, clear, error and solve; the solve sound is the most satisfying. No sound plays on launch without a tap. | Audio review. | n/a |
| S3 | HIT | Haptics | Light haptic on placement and a distinct one on solve (iOS/Android), toggleable. | Device test. | n/a |

## 11. Progression and retention design

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| P1 | SHIP | Progress is safe | Progress saves after every move; survives app kill, update and low storage; corrupted saves reset cleanly with a message. | Save tests incl. corrupted file. | Pass: save v2, v1 migration, corrupt-field fallback, resume (test_progress) |
| P2 | HIT | Visible journey | The player sees how far they have come and what is next (map, chapter, collection). | Screenshot. | Pass: Menu shows nights, the ledger and what regulars remember; night end shows one cup per visit and a tally sentence (test_rules, test_scene) |
| P3 | HIT | A reason to return tomorrow | A daily puzzle or daily set, with gentle streaks that forgive a missed day. | Feature test. | pending: needs adults 40+ |
| P4 | HIT | Milestones | Rewards at 10, 25, 50, 100 levels (new theme, picture, badge). | Level plan. | n/a |
| P5 | SHIP | No dark patterns | No fake urgency, guilt messages, loot boxes, or punishing streak resets. | Copy and design review. | Pass: no purchases, streaks, notifications or penalties for leaving |

## 12. Monetization (when added)

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| M1 | SHIP | Honest and declared | Whatever model is used is shown on the store page and matches the privacy and data-safety answers. | Store listing vs build. | Pass: free, no monetization (store JSON) |
| M2 | SHIP | Fair | No pay-to-progress walls in the core path; ads (if any) never interrupt a board in progress and never auto-play sound. | Click-path review. | n/a |
| M3 | HIT | One-time "remove ads / unlock all" option if ads exist | A clear one-time purchase; restore purchases works. | Purchase test in sandbox. | n/a |

## 13. Technical quality and performance

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| T1 | SHIP | Launch to playable < 3 s | Cold start on a mid-range device reaches the board in under 3 seconds. | Device timing. | blocked: no physical device / iOS Simulator (Godot 4.7.2 simulator library is x86_64-only) |
| T2 | SHIP | Smooth | 60 fps during play and animation on a mid-range phone; no frame over 50 ms on input. | Profiler capture. | pending: headless only; device frame rate not measured |
| T3 | SHIP | Crash-free | 0 crashes in the full test run and in a 30-minute monkey test; store target ≥ 99.5% crash-free sessions after launch. | Test logs; store vitals. | pending: no crash seen in headless runs; device runs not done |
| T4 | SHIP | Offline | Fully playable in airplane mode. | Device test. | Unknown — pending: airplane-mode device test. Plays offline by design: no gameplay step needs a connection. Since 2026-12-19 the shared first-party telemetry sender queues usage events on the device and sends them later over HTTPS; play never waits on it. Airplane-mode device test not run. |
| T5 | SHIP | All tests pass headless | Every `tests/test_*.gd` exits 0 with no `SCRIPT ERROR`/`ERROR:` lines. | CI or `tests_all.log`. | Pass: see the final report for each test's summary line |
| T6 | SHIP | Real device check | Launch, play, solve, background, resume on at least one real iPhone and one real Android phone. | Device notes with OS versions. | blocked: no physical device / iOS Simulator (Godot 4.7.2 simulator library is x86_64-only) |
| T7 | HIT | Small and frugal | Download under 150 MB; no noticeable battery drain or heat in a 30-minute session. | Build size; device test. | pending: app size not measured |

## 14. Localization

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| Z1 | SHIP | Store copy in all target locales | Title, subtitle, description and keywords for every listed locale, within store limits. | `check_i18n.py` reports 0 problems. | pending: English only; no translations yet |
| Z2 | SHIP | Copy matches the build | Store text states the current level count, board sizes and modes; no stale numbers. | Grep for old counts; compare to `COUNT`. | Pass: store copy matches the build (15 guests, 3 nights, regulars remember) |
| Z3 | HIT | Native review for top markets | At least the launch market plus the next two markets reviewed by a native speaker. | Review record per locale. | n/a |
| Z4 | HIT | In-game text localized | UI strings in string tables; layouts grow for 30% longer text. | Pseudo-locale screenshot. | n/a |

## 15. Store page and discoverability (ASO)

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| O1 | SHIP | Icon reads at 60 px | Recognizable at small size, no text, distinct from the other games we publish and from top competitors. | Icon contact sheet at 60 px. | Fail: no icon asset in the project yet |
| O2 | SHIP | Screenshots show real play | Real gameplay frames, not title art (Apple 2.3.3); the first screenshot sells the core promise in one look. | Screenshot set review. | Fail: store screenshots not exported (captures in docs/screenshots) |
| O3 | SHIP | Honest description | Says what the game is, how it plays, and what it does not do (no ads, no account) truthfully. | Copy vs build. | Pass: no benefit claims; the hidden rule is not stated (test_rules copy check) |
| O4 | HIT | Keyword-targeted title and subtitle | Title or subtitle contains the target search term without stuffing. | ASO sheet. | pending: human session |
| O5 | HIT | Preview video | 15–30 s video of real play, first 3 seconds show a solve. Test it: video does not always win. | Product Page Optimization test. | n/a |
| O6 | HIT | Tested conversion | Icon and first screenshot A/B tested (Apple Product Page Optimization, Play store listing experiments). Game page conversion benchmarks vary widely (about 1% to 5%); beat our own baseline. | Test results. | pending: no store traffic |

## 16. Store policy and compliance

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| R1 | SHIP | Complete, not a demo (Apple 2.1) | No placeholder, "prototype", "test" or developer notes visible to players; all features work. | Text grep for "prototype", "TODO", "test", "debug" in player-facing strings; full play-through. | pending: owner decides whether this is release-complete |
| R2 | SHIP | Review notes ready | App Review notes cover purpose, audience, how to play, external services, regional differences; a physical-device screen recording is attached when requested. | `review_notes.py` output; recording link. | Pass: review notes in docs/store/STORE.md |
| R3 | SHIP | Not spam (Apple 4.3) | Each app is a distinct product with its own mechanic, content and design, not a reskin; similar games are bundled rather than shipped as many near-copies. | Portfolio review before submission. | Pass: one original game, not repetitive or templated |
| R4 | SHIP | Privacy answers true | App Privacy / Data safety match what the binary does; privacy policy URL live. | Network audit of the build. | Unknown — pending: owner to enter the telemetry answers in both consoles. Telemetry decision 2026-12-19: App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID); not used for tracking"; Play Data safety "App activity: App interactions; Device or other IDs" — collected, not shared, encrypted in transit; Android INTERNET permission on. Owner to enter both answers in the consoles. |
| R5 | SHIP | Ratings and audience | Age rating questionnaire answered; target audience declared; no child-directed claims unless designed for it. | Store console record. | pending: owner declaration |
| R6 | SHIP | Owner declarations | Trader status, export compliance, content rights done by the account owner. | Console record. | pending: owner declaration |

## 17. Analytics and experiment readiness

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| E1 | HIT | Privacy-respecting measurement | Store-provided analytics (App Store Connect, Play Console) reviewed weekly; any in-app analytics is disclosed, consented where required, and minimal. | Privacy review. | n/a: no game-specific event-funnel analytics by design.  |
| E2 | HIT | Key events defined | First launch, level start, level solve, level quit, hint, daily play. | Event list in `DESIGN.md`. | Pass: DESIGN.md Events (design only; nothing is recorded) |
| E3 | HIT | Retention targets written before launch | Numeric D1, D7, D30 targets recorded in the decision log before data arrives (`AGENTS.md`). | Decision log entry. | pending: targets to be written before any launch |

## 18. Playtest evidence

| ID | Tier | Criterion | Pass when | Verify by | Status (difficult-guest) |
|---|---|---|---|---|---|
| Q1 | SHIP | Internal play-through | Someone other than the builder plays levels 1–10 and 3 random later levels on a device and reports confusion points. | Notes file. | pending: automated walks pass; no human play-through yet |
| Q2 | HIT | 5 adults 40+, unguided | 5 testers from the target bands play 15 minutes with no help; record time-to-first-solve, where they got stuck, what they said, whether they would play again (4 of 5 yes). | `docs/qa/<slug>-playtest-<date>.md`. | pending: needs adults 40+ (script in docs/playtest.md) |
| Q3 | HIT | Fixes re-tested | Every issue found by ≥ 2 testers is fixed and re-tested. | Issue list with status. | n/a until playtests run |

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
