# Foundry telemetry kit (Godot, v2 - 2026-12-19)

First-party usage telemetry for every Godot game, talking to the factory service (`https://telemetry.runlumi.app`, wire format in the telemetry repo's `docs/FACTORY.md` and `sdk/NATIVE.md`). Owner decision 2026-12-19 (`docs/decisions/2026-12-19-factory-telemetry-default-on.md`): **on by default, with a Settings switch, in every game**. `AGENTS.md` makes it mandatory for new games.

## What it does

Four events, nothing else by default: `first_open`, `session_start`, `active_day` (when the UTC day rolls over while the app is open) and `session_end` (with `duration_seconds`), plus `telemetry_queue_loss` when the local queue had to drop events. A game may add coarse explicit events from a short allowlist (`level_start`, `level_complete`, `puzzle_start`, `puzzle_complete`, `hint_used`, `feature_used`, `achievement_unlocked`, `daily_complete`, `tutorial_complete`) with allowlisted properties (`level`, `step`, `result`, `feature`, `duration_seconds`, ...). No content, no free text, no names, no money fields, no hardware or advertising ids, no IP or user agent (the server stores none; it derives a country from the request location).

- **On by default.** In a build with config, the first launch turns telemetry on with no prompt, creates a random install id and queues `first_open`. Policy `opt_in` (cfg key `policy`) is still supported for products that need it.
- **Settings switch.** "Share anonymous usage statistics", on by default. Off cancels the in-flight send, deletes the queue and the install id and keeps only an "opted out" marker, so it stays off across launches. On again creates a new install id.
- **Silent without config.** The endpoint, ingestion key and key id are injected at build time (`res://telemetry.cfg`, git-ignored). No config means `available()` is false: nothing is stored or sent and no switch is shown. Dev builds, Web exports and forks stay dark.
- **Never waits.** Events queue locally; encryption runs on a worker thread; sending is an asynchronous `HTTPRequest` with jitter, exponential backoff and `Retry-After`.
- **Bounded.** 500 events and 256 KiB at most, events older than 7 days dropped, stable event ids across retries.

## Files

| File | Role |
|---|---|
| `telemetry_gcm.gd` | AES-256-GCM. Godot's `AESContext` has only ECB and CBC, so GCM is CTR plus GHASH built on ECB. |
| `telemetry_wire.gd` | base64url, AAD and the encrypted JSON envelope. |
| `telemetry_core.gd` | All rules (policy, consent, allowlists, queue, retry). No nodes or network; testable headless. |
| `telemetry_store.gd` | One JSON file in `user://`, atomic replace. |
| `telemetry.gd` | The autoload `FoundryTelemetry`: config loading, `HTTPRequest`, timers, app lifecycle, the Settings switch. |
| `i18n/strings.json` | The switch label, its description and the privacy footer lines in 79 locales (machine drafts, native review pending). Not vendored; the sync tool merges them into each game's string tables. |
| `tests/`, `test-vectors/` | Not vendored. `gcm.json` is OpenSSL output; `wire.json` is the cross-SDK vector from the telemetry repo. |

## Wiring a game

```bash
python3 tools/sync_foundry_telemetry.py <slug>     # or --all; --check reports drift and missing wiring
```

This copies the kit to `games/<slug>/scripts/telemetry/`, registers the `FoundryTelemetry` autoload, adds `telemetry.cfg` to the iOS and Android presets' `include_filter` (never the Web preset), sets Android `permissions/internet=true`, and merges the switch strings into the game's string tables (rebuilding them with the game's own i18n tool when it has one). `tools/sync_parlor_kit.py` and `tools/store_catalog/presets.py` call it too, so a new game is wired when it gets its kit or its store presets.

The switch: games that use the parlor-kit display toggles get it automatically, right after "High contrast". Any other game places it once in its settings UI:

```gdscript
const Telemetry := preload("res://scripts/telemetry/telemetry.gd")
Telemetry.switch_after(existing_toggle)   # copies a CheckButton's look; a plain toggle button becomes a styled CheckButton
Telemetry.switch_in(settings_container)   # or append a CheckButton
FoundryTelemetry.track("level_complete", {"level": 12})   # optional coarse events
```

Both return null and add nothing in a build without config. `tools/tests/test_telemetry_wiring.py` fails when a game lacks the kit, the autoload, the preset settings, the strings or a switch.

## Apple's own encryption on iPhone

`python3 tools/sync_foundry_telemetry.py --apple <slug>` adds `addons/foundry_apple_net`. On iPhone it takes over sealing (CryptoKit) and sending (URLSession), so the statistics are encrypted only by Apple's system. The random ids of installs, sessions and events still come from the engine's random number generator, which encrypts no data. What is collected, when it is sent and the Settings switch do not change. **If its native part is missing, nothing is sent.** If its script failed to load, the old sender would stay in place, so check that the script is in the exported pack before a release; `test_apple_net.gd` checks that it loads. Do not add a fallback: the game's App Store encryption answer depends on it.

| Part | Role |
|---|---|
| `apple/native/` | Swift and C source, and `build.sh`, which rebuilds the framework in `apple/addon/ios` |
| `apple/addon/` | What a game gets: the framework and the autoload that takes over |
| `apple/test/run.sh` | Mac only: the same source against NIST and OpenSSL values and a local server |

Not verified: a send from a real iPhone. Android is unchanged.

## Build config

Release builds read the GitHub Actions secrets (or local environment variables) of the same names; the key is never printed and the file is deleted after export:

| Variable | Format |
|---|---|
| `TELEMETRY_ENDPOINT` | Base URL, https only: `https://telemetry.runlumi.app` (a full `.../v1/ingest` URL is trimmed). |
| `TELEMETRY_KEY` | The shared client ingestion key: 32 random bytes as base64url without padding (43 characters). Never the operator token. |
| `TELEMETRY_KID` | Key id the service maps to that key, `[A-Za-z0-9_-]{1,32}`; default `v1`. |

```bash
python3 tools/telemetry_config.py --verify-env              # format check, prints no secret
python3 tools/telemetry_config.py <slug>                    # writes games/<slug>/telemetry.cfg (0600), app id from export_presets.cfg
python3 tools/telemetry_config.py <slug> --remove
```

`tools/store_catalog/build_all.sh` does this per game around each export and refuses to build a game without config unless `ALLOW_DARK_BUILD=1`. The app id is the game's package name, the environment is `production`. Debug builds also read `FOUNDRY_TELEMETRY_ENDPOINT/_KEY/_KID/_APP/_ENVIRONMENT` from the environment and report `environment: development`.

## Disclosures that must match

In-game footer and switch text, `docs/store/*` (Apple App Privacy: Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID), Location (Coarse Location), not used for tracking; Google Play Data safety: App activity (App interactions), Device or other IDs and Approximate location, collected, not shared, encrypted in transit), the games privacy page and `tools/store_catalog/qa_checks.py` R4 all say the same thing. Network APIs are allowed only inside the vendored kit (qa_checks T4).

## Tests

```bash
tools/run_game_tests.sh shared/foundry-telemetry     # gcm, core (policies, consent, queue), adapter (switch, lifecycle)
python3 -m unittest tools.tests.test_foundry_telemetry_tools tools.tests.test_telemetry_wiring
```

Verified headless on Godot 4.7.2 (macOS): GCM against NIST cases 14 and 16, OpenSSL vectors of 10 lengths and the shared wire vector; sealing 16 KiB takes about 13 ms on a desktop CPU (the adapter seals off the main thread anyway). **Not verified:** a real iOS or Android device, Web export (WorkerThreadPool and HTTPRequest behavior), and acceptance by the live endpoint (needs the real key).
