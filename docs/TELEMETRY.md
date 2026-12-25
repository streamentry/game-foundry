# Anonymous usage statistics (Game Foundry)

Configured native releases send minimal first-party usage statistics to our own service at `https://telemetry.runlumi.app` via the vendored `shared/foundry-telemetry/` module (Godot) and the Evergrove telemetry build step (Unity). The statistics count monthly active devices (a proxy for MAU) using app opens, sessions and active days. Collection is on by default with an off switch in each game's Settings. Builds without telemetry configuration, Web exports and forks send nothing.

Canonical shared checklist: <https://github.com/RunLumi/telemetry/blob/main/docs/ADOPTING.md>  
Decision records: [2026-12-19 default-on decision](decisions/2026-12-19-factory-telemetry-default-on.md), [2026-12-14 opt-in baseline](decisions/2026-12-14-factory-telemetry-opt-in.md), and [shared/foundry-telemetry/README.md](../shared/foundry-telemetry/README.md).

## Policy

- **On by default, with a Settings switch.** Configured builds start without a prompt. The switch ("Share anonymous usage statistics", translated) lives in Settings and is easy to find.
- **No config, no telemetry.** Builds without `TELEMETRY_ENDPOINT`, `TELEMETRY_KEY`, and `TELEMETRY_KID` read, write, and send nothing, and hide the switch. Web exports and forks stay dark.
- **Opt-out is real.** Turning the switch off clears the queue and install ID, cancels in-flight sends, and stays off across launches. Turning it back on generates a new random install ID.
- **Anonymous means anonymous.** Only allowlisted lifecycle and coarse gameplay counts leave the device: `first_open`, `session_start`, `active_day`, `session_end` (with `duration_seconds`), and `telemetry_queue_loss` (with `dropped_count`). Never send user content, names, typed text, hardware IDs, advertising IDs, or anything about a child's data.

## Build configuration

Three build variables carry the config (never printed, logged, committed, or hardcoded):

- `TELEMETRY_ENDPOINT` — `https://telemetry.runlumi.app`
- `TELEMETRY_KEY` — shared client ingestion key (base64url, 43 characters)
- `TELEMETRY_KID` — key ID (currently `v1`)

Godot games read them through `tools/telemetry_config.py`. Never commit `telemetry.cfg`, `EvergroveTelemetry.json`, or any key, and never put the operator token in a game.

## Store disclosures

Keep in-game text, `docs/store/` copy, privacy pages, and store declarations aligned:

- **Apple App Privacy:** Data Not Linked to You — Usage Data (Product Interaction), Identifiers (Device ID) and Location (Coarse Location), used for analytics, not used for tracking.
- **Google Play Data safety:** App activity (App interactions), Device or other IDs and Approximate location — collected, not shared, encrypted in transit, processed for analytics; users can turn it off in Settings.

Location is declared because the service stores the two-letter country it works out from a request's IP address (never the address itself). Google requires inferred approximate location to be disclosed (owner decision, 2026-12-25).

## Verification

- `python3 tools/tests/test_telemetry_wiring.py`
- `python3 tools/sync_foundry_telemetry.py --check --all`
- `qa_checks.py` T4/R4

Do not claim real-device delivery, live service receipt, or store-form submission until verified directly.
