# Game QA Master Checklist

Use this during prototype playtests, release review and the first 60 days in market. Start with the decision you face.

| Decision | Cheapest useful check | Decision owner |
|---|---|---|
| Build beyond the prototype? | Show one playable loop to the intended players. Watch the first unaided move, where they struggle and whether they choose another round. Check the launch query against actual storefront alternatives (§1, §18). | Producer records proceed, revise or stop. |
| Submit this build? | Run the applicable SHIP checks on the candidate. Confirm store claims, audience declarations and owner authorization. | Release owner signs the record below. |
| Invest another week? | Find the largest measured loss between discovery, first meaningful play and return. Test one explanation (§19). | Founder sets a time or spend cap and review date. |

**How to score.** SHIP rows are release gates. HIT rows are hypotheses to test when relevant. A daily puzzle, haptics or a video earns its place through player evidence. For each gate record `ID / build / platform and device / result / evidence / tester and date`. An applicable gate marked Fail or Unknown blocks submission. Use N/A only when the feature or mechanic is outside the product scope, with a reason. Missing evidence stays Unknown.

Use the numbered-board checks for the Godot puzzle catalog. For another core loop, name its equivalent task before testing, such as making a meaningful village choice and finding its effect after returning. Mosselora also follows its [execution gates](../games/evergrove/docs/specs/09-EXECUTION-CONTROL.md). Record findings per game, platform and language. A pass on one title cannot certify another.

## 1. Concept and demand

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| C1 | SHIP | A real player need | One sentence states what the player gets ("a calm daily logic puzzle with one fair answer") and who it is for (adults 40+, which band). | The game's `DESIGN.md` header. |
| C2 | SHIP | Original | No copied name, art, levels, sound or trade dress; generic mechanics only. | Asset list with source or "original"; level generator in `tools/levelgen/`. |
| C3 | HIT | Search demand exists | The target search term has measured volume in the launch storefront, recorded with source and date. | `docs/research/` keyword sheet; never a guess. |
| C4 | HIT | Clear difference from the top 5 competitors | We name the specific thing we do better (readability, no ads, no timer, fair rules, offline) and it is visible in the first screen. | Competitor table with screenshots and dated review quotes. |
| C5 | HIT | A reason to switch | A target player names their current game, shows a recurring frustration and can demonstrate how this build addresses it. | Record observed behavior and age band. Leave untested bands unknown. |

## 2. The hook: the first 60 seconds

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| H1 | SHIP | First meaningful move within 10 seconds | Time a cold start through the first legal move with a first-time tester. Offline solo play opens directly. | Record launch-to-interactive separately from time spent deciding what to do. |
| H2 | SHIP | The goal is understood without reading a manual | 4 of 5 first-time testers can say what "solved" means after the first board. | Playtest (§18). |
| H3 | SHIP | A first win inside 2 minutes | Level 1 can be solved by a newcomer in under 2 minutes; it teaches one rule only. | Playtest timings; level 1 solver effort is the lowest in the game. |
| H4 | HIT | An "aha" moment in the first 3 levels | Level 2 or 3 asks the player to use the rule in a way level 1 did not show. | Designer note per level; tester reaction. |
| H5 | HIT | A satisfying payoff | Players can identify the move that completed the board and see its consequence with sound and motion disabled. Ask which moment they would replay. | Observe the first solve before prompting. Record the player’s own words. |
| H6 | HIT | A reason to tap "next" | After the first win the next board is one tap away and visibly a little different (new size, new twist, new picture). | Screen recording of level 1 → 2. |
| H7 | HIT | Tutorial measured as a funnel | Measure the first move and first solve. Add a teaching-step event only to answer a specific drop-off question. | Analytics plan (§17). |

## 3. Core loop and gameplay

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| G1 | SHIP | One clear loop | Read board → decide → act → instant feedback → solve → next. Each step is visible on screen. | `DESIGN.md` loop diagram matches the build. |
| G2 | SHIP | Rules are correct and complete | Pure, UI-free rules with tests; every reachable state is handled; no soft-lock. | `tests/test_rules.gd` passes headless. |
| G3 | SHIP | Promised solution properties hold | For deduction puzzles, verify uniqueness and a path using allowed deductions independently. For open-ended games, specify legal outcomes. | Solver counts up to two solutions plus deduction trace, or game-specific outcome tests. |
| G4 | SHIP | Mistakes are cheap | Undo and restart are always available; no move is irreversible without warning. | Scene test: random move, undo, compare full state hash (1,000×). |
| G5 | SHIP | Grader matches the rules | Accept alternative valid outcomes where allowed. Reject near misses and incomplete states. | Compare gameplay grading against an independent rules oracle on fixed fixtures. |
| G6 | HIT | Depth over time | New mechanics or twists keep arriving: introduce → test → combine (one new idea every 8–12 levels). | Level plan in `DESIGN.md`. |
| G7 | HIT | Session fits real life | A typical board takes 1–5 minutes; the game can be left and resumed mid-board without loss. | Playtest timings; kill-app test resumes exact state. |
| G8 | HIT | Optional help that does not spoil | A hint reveals one next deduction, not the answer; using it is never punished harshly. | Hint test per level. |

## 4. Levels and content

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| L1 | SHIP | Launch content matches the promise | The numbered puzzle catalog ships at least 60 verified boards per title. For replayable games, test distinct decisions across repeated sessions against the game design. | Count playable entries through the shipped build and reconcile with the listing. |
| L2 | SHIP | Every board verified | For fixed packs, check every shipped board against its promised solution properties. For generated play, test reproducible seeds and exercise the runtime rejection or fallback path. | Include failing seed, solver output and shipped board ID or generator version. |
| L3 | SHIP | No duplicates | No two levels equal under rotation, reflection or relabeling. | Symmetry check in `test_levels.gd`. |
| L4 | SHIP | Difficulty spikes explained | Compare solver effort with observed retries, hints and quits on introductory boards and predicted spikes. Investigate where the two disagree. | Attach board IDs, timings and the design decision. |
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
| F2 | SHIP | Rapid input stays predictable | Double-tap, tap during resolution and background mid-animation. Each accepted move applies once and controls recover. | Compare visible board, undo history and saved state. |
| F3 | SHIP | Reduce motion | A setting turns off shakes, bursts and large movement; the game stays fully playable. | Motion test with the setting on. |
| F4 | SHIP | Effects return to rest | Every tween ends at its exact rest value; no drift, no stuck scale. | `test_motion.gd`. |
| F5 | SHIP | Flash safety | Check overlapping win, error and transition effects at full intensity. Studio cap is three flashes in any one-second window. | Inspect capture frame by frame at the most intense sequence. |
| F6 | HIT | Movement clarifies play | A player can track what changed through placement, undo and solve. Repeated effects stay brief enough for experienced play. | Watch a newcomer and a returning player complete the same sequence. |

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
| U2 | SHIP | Text ≥ 16 px (canvas units at 414 px width) everywhere | All labels, clues and digits are 16 px or larger; key text 18 px+. | `tests/test_text_size.gd` in every game walks the real scene at 390 pt and fails on any text control under 16 px or any horizontal scroll; screenshots. |
| U3 | SHIP | Controls are easy to hit | Studio targets are 44 × 44 pt on iOS and 48 × 48 dp on Android. Dense boards provide an equivalent precise input, such as zoom or cell selection with confirmation. | Measure effective hit regions and play the densest board on the smallest supported phone. |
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
| X3 | SHIP | Screen-reader play works end to end | Using VoiceOver or TalkBack on the target platform, start a game, inspect the board, move, undo and hear the outcome. Focus returns to the board after closing help. | Physical-device recording or task notes with missed announcements and focus order. |
| X4 | HIT | Adjustable presentation | Larger text option, high-contrast option (target 7:1), and reduce motion. Preferences persist across sessions. | Settings test. |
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
| P1 | SHIP | Progress survives interruption | Kill during save, resume offline and upgrade over a prior supported save. A failed write preserves the last valid save and visibly reports unsaved progress. | Compare board, settings and unlocks before and after. Exercise low storage and corrupted saves. |
| P2 | HIT | Visible journey | The player sees how far they have come and what is next (map, chapter, collection). | Screenshot. |
| P3 | HIT | A reason to return tomorrow | A daily puzzle or daily set, with gentle streaks that forgive a missed day. | Feature test. |
| P4 | HIT | Milestones | Rewards at 10, 25, 50, 100 levels (new theme, picture, badge). | Level plan. |
| P5 | SHIP | No dark patterns | No fake urgency, guilt messages, loot boxes, or punishing streak resets. | Copy and design review. |

## 12. Monetization (when added)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| M1 | SHIP | Honest and declared | Whatever model is used is shown on the store page and matches the privacy and data-safety answers. | Store listing vs build. |
| M2 | SHIP | Fair | No pay-to-progress walls in the core path; ads (if any) never interrupt a board in progress and never auto-play sound. | Click-path review. |
| M3 | SHIP | Paid entitlements survive retries | If purchases exist, test success, cancellation, pending payment, interrupted delivery, duplicate delivery and restore for restorable items. | Store sandbox receipts and entitlement state before and after relaunch. |

## 13. Technical quality and performance

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| T1 | SHIP | Launch to playable < 3 s | Cold start on a mid-range device reaches the board in under 3 seconds. | Device timing. |
| T2 | SHIP | Smooth | 60 fps during play and animation on a mid-range phone; no frame over 50 ms on input. | Profiler capture. |
| T3 | SHIP | Stable candidate | Complete the core path and a 30-minute randomized input run without a crash or freeze. Repeat after an interruption. | Save the seed, build, device log and symbol files so failures can be reproduced and diagnosed. |
| T4 | SHIP | Offline | Fully playable in airplane mode. | Device test. |
| T5 | SHIP | Engine and content checks pass | Godot catalog runs pinned headless import and game tests with clean logs plus applicable Python checks. Mosselora runs .NET 8 domain tests and Unity editor and mobile build checks. | Link commands, commit, exit codes and logs. |
| T6 | SHIP | Real device check | Launch, play, solve, background, resume on at least one real iPhone and one real Android phone. | Device notes with OS versions. |
| T7 | HIT | Small and frugal | Download under 150 MB; no noticeable battery drain or heat in a 30-minute session. | Build size; device test. |

## 14. Localization

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| Z1 | SHIP | Store copy in all target locales | Title, subtitle, description and keywords for every listed locale, within store limits. | `check_i18n.py` reports 0 problems. |
| Z2 | SHIP | Copy matches the build | Store text states the current level count, board sizes and modes; no stale numbers. | Grep for old counts; compare to `COUNT`. |
| Z3 | SHIP | Published locale reviewed | A fluent native reviewer approves each submitted listing for meaning, terminology and claims. Use the approved English listing while translations await review. | Reviewer, date and approved copy per locale. |
| Z4 | HIT | In-game text localized | UI strings in string tables; layouts grow for 30% longer text. | Pseudo-locale screenshot. |

## 15. Store page and discoverability (ASO)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| O1 | SHIP | Icon reads at 60 px | Recognizable at small size, no text, distinct from the other games we publish and from top competitors. | Icon contact sheet at 60 px. |
| O2 | SHIP | Screenshots show real play | Real gameplay frames, not title art (Apple 2.3.3); the first screenshot sells the core promise in one look. | Screenshot set review. |
| O3 | SHIP | Honest description | Says what the game is, how it plays, and what it does not do (no ads, no account) truthfully. | Copy vs build. |
| O4 | HIT | Keyword-targeted title and subtitle | Title or subtitle contains the target search term without stuffing. | ASO sheet. |
| O5 | HIT | Preview video | 15–30 s video of real play, first 3 seconds show a solve. Test it: video does not always win. | Product Page Optimization test. |
| O6 | HIT | Store creative earns installs | Compare one changed asset against the original in the same storefront and traffic mix. Declare metric, minimum useful lift and stopping rule first. | Store experiment export with exposure, conversions and uncertainty. Low traffic can leave the result inconclusive. |

### 15a. Long-tail discovery contract (SHIP)

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| DISC1 | SHIP | Intent and evidence | Exact query, market, language, platform, dated measured demand and observed competitor gap recorded; distinct primary owner | Discovery manifest + portfolio registry |
| DISC2 | SHIP | Truthful metadata | Selected locale metadata passes limits and native review; screenshot story and game behavior deliver the actual promise | Claim-to-build trace + device review |
| DISC3 | SHIP | Web/GEO | Canonical public product/support page has useful rules, real facts and available links; mobile/indexability check; no doorway pages or fake schema | Public browser, crawl checks, sitemap and real language variants |
| DISC4 | SHIP | Learning | D7/60-day thresholds, denominators, observation dates and source limitations predeclared | Discovery manifest; platform analytics after release |

Run `python3 tools/check_discovery.py --release <slug>`; structural pass does not replace manual review. See [the discovery standard](decisions/2026-12-10-long-tail-discovery-strategy.md).

## 16. Store policy and compliance

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| R1 | SHIP | Complete, not a demo (Apple 2.1) | No placeholder, "prototype", "test" or developer notes visible to players; all features work. | Text grep for "prototype", "TODO", "test", "debug" in player-facing strings; full play-through. |
| R2 | SHIP | Review notes ready | App Review notes cover purpose, audience, how to play, external services, regional differences; a physical-device screen recording is attached when requested. | `review_notes.py` output; recording link. |
| R3 | SHIP | Not spam (Apple 4.3) | Each app is a distinct product with its own mechanic, content and design, not a reskin; similar games are bundled rather than shipped as many near-copies. | Portfolio review before submission. |
| R4 | SHIP | Privacy answers true | App Privacy / Data safety match what the binary does; privacy policy URL live. | Network audit of the build. |
| R5 | SHIP | Ratings and audience | Actual audience, store questionnaire and build features agree. Record the declaration for each store. | Store console record. |
| R6 | SHIP | Owner declarations | Trader status, export compliance, content rights done by the account owner. | Console record. |

## 17. Analytics and experiment readiness

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| E1 | HIT | Privacy-respecting measurement | Store-provided analytics (App Store Connect, Play Console) reviewed weekly; any in-app analytics is disclosed, consented where required, and minimal. | Privacy review. |
| E2 | HIT | Key events defined | First launch, level start, level solve, level quit, hint, daily play. | Event list in `DESIGN.md`. |
| E3 | SHIP | Acquisition and return measurable | Before launch record numeric D1, D7 and D30 targets, cohort definition, source coverage and review date. Verify a permitted source can report the chosen measures. | Decision log plus a reporting dry run. Label attribution gaps. |

## 18. Playtest evidence

| ID | Tier | Criterion | Pass when | Verify by |
|---|---|---|---|---|
| Q1 | SHIP | Internal play-through | Someone other than the builder plays levels 1–10 and 3 random later levels on a device and reports confusion points. | Notes file. |
| Q2 | HIT | Five unguided sessions | Recruit five first-time players from the intended band. Ask them to play as they would at home. After the first win, let them stop or continue. | Record age band, device, prior genre experience, help needed, first solve and voluntary next round as counts out of five. |
| Q3 | HIT | Fixes re-tested | Every issue found by ≥ 2 testers is fixed and re-tested. | Issue list with status. |

## 19. Hit signals (measured after launch)

Before launch, write the thresholds, minimum mature cohort size, decision date and maximum investment into the [decision log](research/decision-log.md). The numbers below are studio experiment defaults. Record any game-specific replacements before observing results.

| Question | Measure and working target | Decision if weak |
|---|---|---|
| Can players find us? | First-launch goal of 1,000 non-branded organic installs within 60 days. Record storefront, source and attribution coverage. When query attribution is unavailable, report search installs separately and mark the non-branded count unknown. | Inspect impressions for the intended storefront and query where available. Recheck demand before commissioning content. |
| Does the listing attract the intended player? | First-time downloads divided by eligible product-page visitors where supported. Keep the console’s denominator, platform, locale and source attached to each rate. Compare against the same title’s baseline. | Show the first screenshot to five target players. Ask what they expect to do, then compare their predictions with the first board. Test the most common mismatch. |
| Do players reach the payoff? | For each first-session cohort, count distinct players who start, make a legal move, solve and start again. Report each step over its preceding step. Initial first-board solve target is 90% of starters. | Replay the largest loss on the affected build and device. Observe a newcomer before changing difficulty. |
| Do players return? | Working D1/D7/D30 targets are 35% / 15% / 6%. For exact-day retention count unique first-time players active on day N divided by their eligible install cohort. Fix timezone, day boundaries and qualifying activity. Record store-specific definitions when they differ. | Below 25% D1 or 8% D7 after 1,000 eligible installs, pause new content. Check crashes, source mix and onboarding before choosing a fix. |
| Can growth pay for itself? | For paid acquisition, compare acquisition cost per new player with realized net proceeds per acquired player over the same payback window, after refunds, store fees and variable serving costs. Record margin and cash limit before spending. | Hold expansion if mature cohorts miss the declared margin or payback limit. For a free pilot, compare cost per returning D7 player with the founder’s learning budget. |

Show numerator, denominator, cohort dates and uncertainty for every decision. An immature cohort or an interval spanning the decision threshold leaves the result open. Segment by build and platform before pooling. If an opt-in sample excludes offline players, state the coverage. Five observed playtests can locate a problem but cannot estimate market retention.

**First week after release.** Name one person to verify a fresh store install, incoming crash reports and the support link on launch day. Review crashes, Android freezes, purchase failures and lost saves daily in week one. A confirmed save-loss or duplicate-charge incident triggers a rollout halt where available, support triage and a verified forward fix. Record affected builds, owner, next check and recovery evidence. Review D7 once the cohort matures.

## Release decision record

Copy this block into the release issue. Use the [publishing workflow](store-publishing-workflow.md) for submission and the [release tracker](../store/release-status.csv) for each platform’s actual state.

- **Candidate** — game, commit, version/build, platform, supported OS range, storefronts, locales and release owner.
- **Evidence** — link the scored rows, automated results and physical-device runs. Include clean install, upgrade where applicable, first launch offline, interrupted session and resume. Record device, OS and build for each run.
- **Player evidence** — observed age bands, tester counts, first-session failures and fixes verified on the candidate. Write “age fit not validated” for missing evidence. Record any remaining issues and owners.
- **Conditional features** — for accounts or family play, test consent and deletion where applicable, invite rejection, disconnection and return to solo play. For Mosselora, resolve the child-audience declaration before submitting a build designed for children.
- **Decision** — Hold for each failed or unknown applicable SHIP row in §§1–18. Otherwise record Ready for submission, the approving owner, launch metrics and next review date. Submit only with explicit authorization for that release.

A historical catalog audit on 2026-11-29 reported headless coverage and 60 boards per Godot title. It recorded gaps in physical-device, screen-reader and audience testing. Recheck the actual candidate before using any historical result.

Latest catalog re-score (2026-12-01, round 3; measured on the store-catalog branch builds before they were merged):

- **Re-scored 2026-12-01 (round 3):** 72 of 99 checks pass in all 33 Godot games, 4 more pass in code or repo pending a phone, players or the next store version (S2 sound, S3 haptics, G7 board times, O4 keyword subtitles), 1 is partly met (L7 runway, needs measured solve times), 2 fail (R2 Apple recording, Z3 native translation review) and 19 need people, devices, the account owner or (X3) a Godot version with a mobile screen-reader bridge. Round 3 moved F1, F6, U8, P1, L4, H4, H1, H5, H6, O2, A4, A5 and C4 to pass (`docs/qa/qa-round-3-2026-11-30.md`). 802/802 test files pass. (The 2026-11-30 line said "58 of 98"; the checklist has 99 checks and that pass list held 59.)
- **Partly met:** L7 runway — 25 journeys reach about 10 hours at unmeasured per-board estimates; Hitori Grove, Sliding Tiles, Numberlink Paths, Vowel Garden, Word Search Shores and Word Ladder Lane fall 0.1–1.7 h short, and Good Eye (6.7 h) and Odd Bloom (3.3 h) rely on an endless Practice mode.
- **Still failing:** the Apple review recording (R2) and native review of the 76 store translations (Z3); not done: playtests with adults 40+, VoiceOver/TalkBack, device timings, store experiments, Apple 4.3 review, owner declarations.

## Primary references

- Studio demand evidence and first-game selection. [Research guide](research/README.md) · [First-game decision](research/first-game-decision-2026-11-21.md)
- Platform review and truthful metadata. [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [Google Play policy center](https://play.google.com/about/developer-content-policy/)
- Input, labels and visual contrast. [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps)
- Store creative experiments. [Apple product page optimization](https://developer.apple.com/app-store/product-page-optimization/)
