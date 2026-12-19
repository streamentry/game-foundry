# Opt-in factory telemetry: built, not enabled (2026-12-14)

**Status:** superseded on 2026-12-19 by [default-on factory telemetry in every game](2026-12-19-factory-telemetry-default-on.md). Kept as the record of what the claims were and where they lived.

## What exists

| Stack | Games | Integration | Where |
|---|---|---|---|
| Godot 4.7.2, GDScript | 92 of 93 under `games/` | Shared kit, vendored per game on request | `shared/foundry-telemetry/`, `tools/sync_foundry_telemetry.py`, `tools/telemetry_config.py` |
| Unity 6.3, C# (Mosselora = `games/evergrove`) | 1 | Pure C# client in `Assets/Scripts/Core/Telemetry*.cs`, Unity glue compiled out unless `EVERGROVE_TELEMETRY` is defined | `games/evergrove/docs/TELEMETRY.md` |

Both speak the factory service's AES-256-GCM envelope (`https://telemetry.runlumi.app`, ingestion key plus key id `v1`, injected at build time and never committed). Both are off until an explicit player choice, send `first_open`, `session_start`, `active_day`, `session_end` plus a few coarse explicit events, and wipe everything on opt-out. Godot's `AESContext` has no GCM and Unity IL2CPP cannot be assumed to have `AesGcm`, so each port implements GCM over ECB and is tested against NIST cases, OpenSSL output and the cross-SDK wire vector.

## What it contradicts today

Every shipped game says it collects nothing. Enabling telemetry in any build means each of these must change together, by the owner, with Apple App Privacy and Play Data Safety updated to match:

1. **Policy.** `AGENTS.md` "Standing release authorization" and "Store forms for local-only games" let agents answer "no data collected" because the games are "offline, local-only, ad-free and collect no data". That authorization does not cover a build with telemetry. Mosselora is excluded from it already.
2. **Store copy.** 76 `games/*/docs/store/en-US.json` files carry `privacy_and_data_safety` ("No data collected (offline, no SDKs)", one says "no network code"); 96 files under `games/*/docs/store/` say "No data collected" in total (STORE.md and localized copies included).
3. **Privacy pages.** `sites/puzzles/public/privacy/index.html` ("What we collect: Nothing. The games play fully offline... do not request internet access"); `games/evergrove/site/src/pages/privacy.astro` (website only; the mobile policy is still unwritten per `games/evergrove/docs/qa/mosselora-privacy-source-review-2026-11-24.md`).
4. **Export presets.** 83 `games/*/export_presets.cfg` set `permissions/internet=false`.
5. **QA gate.** `tools/store_catalog/qa_checks.py` T4 ("offline: no network classes in game scripts; Android INTERNET permission off"). It scans only `scripts/*.gd`, so a vendored `scripts/telemetry/` slips past it silently; reconcile by hand or extend T4.
6. **In-game text.** "No ads, no account, no tracking. Plays offline." in `scripts/main.gd`, `sheets.gd` or `palette.gd` of acrostic-notes, backgammon-table, canasta-table, checkers-porch, chess-puzzles-table, codeword-press, crazy-eights-table, cribbage-table, daily-fill-in, daily-logic-mystery, dominoes-table, euchre-table, farkle-table, four-in-a-row-table, freecell-table, gin-rummy-table, hanafuda-garden, hearts-table, killer-sudoku-table, ledger-math, mancala-shore, mine-sweep-table, pinochle-parlor, pyramid-table, spades-table, ten-pair-table, tripeaks-table, yatzy-veranda. "No timer, no account, no ads (or tracking). Your progress stays on this device." in the `scripts/main.gd` of akari-evening, battleship-harbor, cutting-room, kropki-pairs, kuromasu-windows, nonogram-canvas, numberlink-paths, pipe-garden, ripple-rooms, sliding-tiles. Also attention-span (`main.gd:38`), note-and-dissolve (`main.gd:769`), orbit-decay (`main.gd:37`), right-of-way (`main.gd:36`), takuzu-lab (`main.gd:361`). Mosselora: "No tracking by default" and the `privacy` locale key (`EvergroveApp.Research.cs`, `Resources/Evergrove/Locales/*.json`), "These dates stay on this phone. They are never sent anywhere." (`EvergroveApp.Dates.cs:62`).
7. **Tests that pin the claim.** `games/note-and-dissolve/tests/test_copy.gd` (privacy must start with "No data collected"), `games/evergrove/Tests/NoSignupWallTests.cs` (no network or account on first run; now skips the `EVERGROVE_TELEMETRY` region, the only existing guard changed), `tools/verify_evergrove_project.py` (LocalPlaytest and ReturnDiary stay offline).
8. **The "Zero Telemetry Seal" / offline private crest.** `docs/improvements/I78-offline-private-garden-crest.md` and the generator `tools/execute_batch_76_to_85.py` (lines 140 and 151) claim a "100% Offline, Private Garden, Zero Telemetry" crest. On `main` the research page `games/evergrove/research/first-minute/index.html:210` reads "Mosselora · Offline & Private Garden". Not changed. A Mosselora build with `EVERGROVE_TELEMETRY` and consent on would make it false.
9. **Product direction.** `games/evergrove/docs/specs/proposals/measurement-decision-2026-11-24.md` (store builds rely on platform aggregates; a first-party endpoint needs founder approval), `games/evergrove/docs/specs/02-FEATURE-BACKLOG.md` ("always-on analytics" rejected) and `06-ENGINEERING-AND-RELEASE.md`. `docs/qa/launch-measurement-plan-2026-11-29.md` also states the catalog games collect no analytics and measure through App Store Connect and Play Console only. `AGENTS.md` and `docs/architecture.md` ("Analytics: privacy-aware event schema before integrating an SDK") do call for measurement; this record does not resolve that tension.

## Rules for agents until the owner decides

- Do not run `tools/sync_foundry_telemetry.py` for a game, and do not define `EVERGROVE_TELEMETRY` in a store build, without the owner's written go-ahead for that game.
- Never commit `telemetry.cfg`, `EvergroveTelemetry.json` or any key. Use the ingestion key only; the operator token never goes in an app.
- Report only what a real build and the live service show. Nothing here has run on a device or against the live endpoint.
