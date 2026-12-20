# Evergrove AGENTS.md — source-grounded execution contract

> **Mosselora is Evergrove.** Evergrove is the internal codename; Mosselora is the public name. Keep internal identifiers; use Mosselora for player-facing text. Logo and app icon masters: `brand/` (copies in `Assets/Branding/` and `site/public/brand/`).

Read [repository AGENTS.md](../../AGENTS.md) and the [Evergrove handbook](docs/README.md) **before** changing this Unity/C# project.

**End-game direction (founder, 2026-11-25):** build toward the village the player grows. Read the [end-game design and taste charter](docs/specs/proposals/endgame-village-2026-11-25.md) before any player-facing work. Taste is the top priority, and nothing half-finished ships. It is the approved engine exception in Game Foundry's mostly Godot portfolio.

The separate [37-feature product specifications](docs/specs/README.md) are **proposals** (P0/P1/P2), not part of the current implemented contract. The [execution gates](docs/specs/09-EXECUTION-CONTROL.md) and [machine-readable verification registry](docs/specs/verification-matrix.json) control readiness: **M1 real Unity build → M2 devices/recovery/privacy → M3 first-session usability → M4 puzzle-identical narrative comparison → M5 certified locales → M6 commercial release**. New P1/P2 features are blocked by evidence, not a high abstract score. Check the as-built handbook and code before taking a proposed feature into a PR.


## Player invariant

**Short, satisfying spatial play must have a clear, truthful consequence in the village and the next puzzle.** No extra AI, servers, content volume or art polish unless it can improve a player behavior observable in testing.

**Family goal (2026-11-25):** grandparents, parents and children should be able to play together gently, and the game should connect older players with family rather than only entertain them ([vision section 1a](vision.md#1a-family-play-connection-not-only-entertainment)). Keep family play cooperative, one-device first, free of timers, scores between players, chat, strangers and guilt, and collect no data about children. Weigh every feature by whether it keeps the game playable side by side.

## Clever return nudges (required)

Follow the root [Game Foundry nudge contract](../../AGENTS.md#clever-return-nudges-are-a-core-feature-of-every-game-founder-2026-12-14-expanded-2026-12-20): ship **very clever, smart, authentic — and, where fitting, unconventional — local return nudges** designed to invite players back naturally every few days. Ground every nudge in real village or watercourse state (never generic "we miss you" filler, never guilt, timers, scarcity, or streak pressure). Keep nudges fully local, opt-in after a first satisfying finish, respectful of quiet hours and frequency caps, and free of any data collection about children or family members.

## Source authority

- `Assets/Scripts/Core/PipeRules.cs` and `ReactiveWatercourses.cs`: pure water puzzle and branching mathematics.
- `Assets/Scripts/Core/WorldModel.cs`: authoritative progress and save schema; maintain v1/v2/v3 → v4 migration.
- `Assets/Scripts/Core/VillageChoicePreview.cs`: detached result evaluated through the real `Choose` transition. Inspection, comparison and dismissal must never mutate or save the live world; only explicit confirmation commits.
- `Assets/Scripts/Core/VillageScenePlan.cs`: derived read-only world illustration.
- `Assets/Scripts/Core/VillageStory.cs`: longer English manuscript; `LocalizedVillage.cs` and `GameLocalization.cs`: compact 30-language runtime copy.
- `Assets/Scripts/Unity/EvergroveApp.cs`: Unity UI, not another world authority.
- `Assets/Scripts/Core/SaveJournal.cs` + `Assets/Scripts/Unity/WorldStore.cs`: validated primary/backup/staged recovery, safe backup rotation, and explicit write block when all slots fail. The UI warns and requires a confirmed reset; **physical interruption and recovery remain unverified**.
- `Assets/Scripts/Unity/PaintedVillage.cs` / `VillageIllustration.cs` / `VillageDiorama.cs`: painted 2D, procedural fallback and development-only experimental 2.5D.
- `Assets/Scripts/Unity/WorldClient.cs` and `backend/`: detached prototype, not real cloud game sync.

## Definition of done

1. State one **observable player value**, strongest counterargument, and cheapest disproof.
2. Keep world events deterministic and the user-visible cause ↔ effect contract coherent.
3. Update pure C# tests for all 12 base puzzles, 33 subsequent variants, corrupted saves, migrations, localization and any new action. No “test passed” without a run.
4. Run `dotnet run --project games/evergrove/Tests/Evergrove.Core.Tests.csproj --configuration Release` and `python3 tools/verify_evergrove_project.py`.
5. Unity import/compile and physical mobile QA are **separate** gates. When not executed, explicitly say **not run** even if C# CI is green.
6. Update the relevant handbook chapter in `docs/` and the existing test/decision log in the same PR. Prefer precise diffs to duplicative megadocs.
7. Keep the first-party factory telemetry (mandatory per the [repository AGENTS.md](../../AGENTS.md), owner decision 2026-12-19): anonymous usage statistics, on by default in builds with config, with the "Share anonymous usage statistics" switch in Settings; see [docs/TELEMETRY.md](docs/TELEMETRY.md). Send only its allowlisted coarse events, never garden content, names, dates, text, hardware or advertising ids. Avoid tracking, any other external send, third-party analytics, attribution, crash or ad SDKs, monetization, backend deployment, new third-party assets and app-store publishing without explicit scope and evidence.

## Never claim

- That 90°/180°/270° variants are 33 independent authored ecosystem simulations.
- That NPCs have agent goals or learned conversational memory.
- That Living World vs PuzzleOnly isolates narrative after chapter 1; the puzzle differs. Only Living vs **PuzzleMatched** (same variant schedule) is puzzle-identical. Its facilitator UI is wired in development builds; no human comparison result is recorded.
- That 30 locale catalogs mean 30 native-reviewed, RTL/Indic-safe releases.
- That .NET tests prove Unity Editor, iOS or Android works.
- That Evergrove as a public app name is cleared, or that global market demand is established.
- That Mosselora reduces loneliness, improves wellbeing or helps memory, or that families play it together, until a co-play feature exists and evidence supports the wording. Store copy describes only what the game lets people do.

## Highest-leverage unfinished action

Historical licensed M1 builds and simulator/emulator runs are linked in [build QA](docs/BUILD_AND_QA.md). They do not verify later changes. For the current revision, with a licensed Unity 6.3 Editor on a maintainer Mac, run `bash tools/evergrove_unity_local_preflight.sh smoke` then `Android`/`iOS` to collect actual private build logs/hashes; every run creates an isolated `.evergrove-evidence/<SOURCE_SHA>/<MODE>/run-*/` directory, and its Editor log must name that same run's binary output path; the unlicensed source CI cannot satisfy M1. The first import may generate untracked Unity metadata: the preflight records SHA-256 and flags incomplete source provenance. Review/commit real generated `.meta`, lockfiles and settings, then rerun before certifying reproducibility. Preserve `.evergrove-evidence/` locally and keep it out of the public repo.

Compile the current source and run the updated `DevQaTour` (authored but not run for the 2026-11-26 preview change). Verify select/compare/close/confirm, final-chapter semantics, save recovery, input and text on a physical phone; then watch an uncoached relevant adult navigate chapters 1 and 2. Record whether the preview is understood as unsaved and whether the **previous village choice** is understood without hints. The next branch should respond to that evidence, not to speculative scope.
