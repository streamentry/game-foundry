# Factory telemetry on by default in every game (2026-12-19)

**Status:** decided by the owner on 2026-12-19. Supersedes [2026-12-14: opt-in, built, not enabled](2026-12-14-factory-telemetry-opt-in.md), which lists every claim this decision made false.

## Decision

On 2026-12-19 the owner asked: "setup telemetry for game-foundry, app-foundry, windows-foundry, mac-foundry, update the agents.md to mandatory auto setup telemetry for new app so that we can have analytics". Asked to choose, the owner picked:

- **On by default**, with an opt-out switch in Settings ("Share anonymous usage statistics", on by default). No consent prompt.
- **All games**: every existing game and every new one, wired automatically when a game is created.
- Changes land as pull requests, merged when green, with the CI secrets set.

This is the founder decision that `AGENTS.md` and `docs/research/measurement-decision-2026-11-24.md` required before any game collects usage data.

## What ships

| Stack | Games | How |
|---|---|---|
| Godot 4.7.2 | all 92 under `games/` with `project.godot` | `shared/foundry-telemetry/` vendored to `scripts/telemetry/` by `tools/sync_foundry_telemetry.py`, autoload `FoundryTelemetry`, switch after the parlor-kit High contrast toggle or placed by the game |
| Unity 6.3 (Mosselora = `games/evergrove`) | 1 | C# client compiled into every build; config, not a scripting define, decides |

- Events: `first_open`, `session_start`, `session_end` (with `duration_seconds`), `active_day`, `telemetry_queue_loss`, and the allowlisted coarse gameplay events with allowlisted properties. Never content, names, free text, answers, hardware or advertising ids.
- Identity: a random install id created on the device, deleted when the switch goes off. The server derives a country from the request location and stores no IP address or user agent. Raw events 90 days, then daily counts.
- Transport: HTTPS plus the factory AES-256-GCM envelope to `https://telemetry.runlumi.app/v1/ingest`.
- Off switch: cancels in-flight sends, deletes the queue and install id, stays off across launches.
- Builds without config (dev, Web playtests, forks) send and store nothing and show no switch.

## Build config

Release builds read the GitHub Actions secrets `TELEMETRY_ENDPOINT` (base URL, `https://telemetry.runlumi.app`), `TELEMETRY_KEY` (32-byte client ingestion key, base64url without padding) and `TELEMETRY_KID` (`v1` unless rotated). `tools/telemetry_config.py` writes the git-ignored `games/<slug>/telemetry.cfg` per Godot game and `tools/store_catalog/build_all.sh` stages and deletes it around each export; the Evergrove build step stages `EvergroveTelemetry.json` the same way. One app id per game (its package/bundle id), environment `production`.

## Disclosures

- In game: the footers that said "no tracking" or "no network" now say the game sends anonymous usage statistics that can be switched off; the switch explains itself.
- Apple App Privacy: Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID). Data Used to Track You: none.
- Google Play Data safety: App activity (App interactions) and Device or other IDs: collected, not shared, encrypted in transit.
- Privacy pages: `https://runlumi.app/games/privacy/` (built by `tools/store_catalog/site.py`) and Mosselora's site.
- Claims that stay true: no ads, no account, plays offline, no user content uploaded, not used for tracking.

## Open questions for the owner

- **Export compliance.** The iOS presets declare `ITSAppUsesNonExemptEncryption=false`. The build now encrypts its own usage statistics with AES-GCM over HTTPS. This is standard encryption that is usually exempt, but the answer must be confirmed before the first upload. **Update, 2026-12-23:** Apple's help pages list a French declaration for standard algorithms that its system does not provide, when an app is sold in France. The engine's HTTPS and our own AES-GCM are both of that kind, so `false` looks wrong for a build that sends statistics that way. The owner chose to move iPhone builds to Apple's own encryption (`shared/foundry-telemetry/README.md`), starting with Killer Sudoku Table 1.1.0. Every other iPhone game needs the same add-on, or another answer, before its next release. The owner still confirms the answer. This is our reading, not legal advice.
- **Legal wording.** Whether "anonymous" fits a random install id under GDPR (it may be pseudonymous), whether a legal-basis section is needed for on-by-default collection, and the children/COPPA/Play Families position.
- **Translations** of the switch, footers and store text are machine drafts pending native review, as for all other localized text.

## Enforcement

`AGENTS.md` makes the telemetry mandatory. `tools/tests/test_telemetry_wiring.py` and `python3 tools/sync_foundry_telemetry.py --check --all` (CI) fail when a game lacks the kit, the autoload, the export settings, the strings or the switch; `tools/store_catalog/qa_checks.py` T4 allows network APIs only in the vendored kit and R4 requires the disclosure in each game's store record.
