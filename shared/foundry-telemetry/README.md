# Foundry telemetry kit (Godot, v1 - 2026-12-14)

Opt-in usage telemetry for the Godot games, talking to the factory service (`https://telemetry.runlumi.app`, wire format in the telemetry repo's `docs/FACTORY.md` and `sdk/NATIVE.md`). **Not wired into any game, and not vendored anywhere.** Read "Before you ship it" first.

## What it does

Four events, nothing else by default: `first_open`, `session_start`, `active_day` (when the UTC day rolls over while the app is open) and `session_end` (with `duration_seconds`). A game may add coarse explicit events from a short allowlist (`level_start`, `level_complete`, `puzzle_start`, `puzzle_complete`, `hint_used`, `feature_used`, `achievement_unlocked`, `daily_complete`, `tutorial_complete`) with allowlisted properties (`level`, `step`, `result`, `feature`, `duration_seconds`, ...). No free text, no money fields, no hardware or advertising ids, no IP or user agent (the server stores none).

- **Off by default.** Nothing is stored or sent until the game calls `set_consent(true)` from an explicit player choice.
- **Silent without config.** The endpoint, ingestion key and key id are injected at build time (`res://telemetry.cfg`, git-ignored). No config means `available()` is false and every call does nothing.
- **Never waits.** Events queue locally; encryption runs on a worker thread; sending is an asynchronous `HTTPRequest` with jitter, exponential backoff and `Retry-After`.
- **Bounded.** 500 events and 256 KiB at most, events older than 7 days dropped, stable event ids across retries.
- **Opt-out wipes.** `set_consent(false)` clears the queue, the install id and the local file and ignores any in-flight response. Re-enabling creates a new random install id.

## Files

| File | Role |
|---|---|
| `telemetry_gcm.gd` | AES-256-GCM. Godot's `AESContext` has only ECB and CBC, so GCM is CTR plus GHASH built on ECB. |
| `telemetry_wire.gd` | base64url, AAD and the encrypted JSON envelope. |
| `telemetry_core.gd` | All rules (consent, allowlists, queue, retry). No nodes or network; testable headless. |
| `telemetry_store.gd` | One JSON file in `user://`, atomic replace. |
| `telemetry.gd` | The `Node` a game adds: config loading, `HTTPRequest`, timers, app lifecycle. |
| `tests/`, `test-vectors/` | Not vendored. `gcm.json` is OpenSSL output; `wire.json` is the cross-SDK vector from the telemetry repo. |

## Use in a game

```bash
python3 tools/sync_foundry_telemetry.py --acknowledge-privacy-gates <slug>   # copies to games/<slug>/scripts/telemetry/
```

```gdscript
var telemetry := preload("res://scripts/telemetry/telemetry.gd").new()
add_child(telemetry)
if telemetry.available():
    # show a settings switch bound to telemetry.consent(); call set_consent(true) only from the player's choice
    pass
telemetry.track("level_complete", {"level": 12})
```

Build time, for a release export (the key never goes in git; it is read from the environment and never printed):

```bash
FOUNDRY_TELEMETRY_ENDPOINT=https://telemetry.runlumi.app FOUNDRY_TELEMETRY_KEY=<ingestion key> \
  python3 tools/telemetry_config.py <slug>          # writes games/<slug>/telemetry.cfg, app id from export_presets.cfg
# add telemetry.cfg to the preset's include_filter, set permissions/internet=true on Android, export
python3 tools/telemetry_config.py <slug> --remove   # delete the file again
```

Debug builds also read `FOUNDRY_TELEMETRY_ENDPOINT/_KEY/_KID/_APP/_ENVIRONMENT` from the environment and report `environment: development`.

## Before you ship it

Every Godot game here tells the player and the stores that it collects nothing: "No ads, no account, no tracking. Plays offline." in the app, "No data collected" in `docs/store/*`, a privacy page that says "Nothing", Android `permissions/internet=false`, and `tools/store_catalog/qa_checks.py` T4 fails on network APIs. Telemetry contradicts all of them for a build that enables it. The owner has to decide per game and then update the in-app text, store declarations (Apple App Privacy, Play Data Safety), privacy page and export preset together, and add a localized consent screen. The list of affected files is in `docs/decisions/2026-12-14-factory-telemetry-opt-in.md`. Note that T4 only scans `scripts/*.gd`, so a vendored `scripts/telemetry/` does not trip it; reconcile by hand.

## Tests

```bash
tools/run_game_tests.sh shared/foundry-telemetry     # gcm (31 checks), core (149), adapter (21)
python3 -m unittest tools.tests.test_foundry_telemetry_tools
```

Verified headless on Godot 4.7.2 (macOS): GCM against NIST cases 14 and 16, OpenSSL vectors of 10 lengths and the shared wire vector; sealing 16 KiB takes about 13 ms on a desktop CPU (the adapter seals off the main thread anyway). **Not verified:** a real iOS or Android device, Web export (WorkerThreadPool and HTTPRequest behavior), and acceptance by the live endpoint (needs the real key).
