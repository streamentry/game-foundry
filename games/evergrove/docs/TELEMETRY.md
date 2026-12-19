# Mosselora usage telemetry (on by default, config decides)

**Status (2026-12-19): owner decision.** Every Game Foundry game, Mosselora included, ships first-party usage telemetry, **on by default**, with a "Share anonymous usage statistics" switch in Settings that is on by default. Turning it off deletes the queue and the random install id from the device and stops sending; it stays off. A build without telemetry config sends nothing. This replaces the opt-in, compiled-out design of 2026-12-14 and the "platform aggregates only" rule of the [measurement decision 2026-11-24](specs/proposals/measurement-decision-2026-11-24.md) for this one first-party channel.

## How a build decides

| Layer | What happens |
|---|---|
| Code | `Assets/Scripts/Unity/MosseloraTelemetry.cs` and its one call site in `EvergroveApp.Board.cs` compile into every build. No scripting define. |
| Build | `Assets/Editor/EvergroveTelemetryBuild.cs`, called by `EvergroveBuild.Build()`, reads `TELEMETRY_ENDPOINT`, `TELEMETRY_KEY`, `TELEMETRY_KID` (falls back to `EVERGROVE_TELEMETRY_*`). With neither endpoint nor key set it does nothing. Otherwise it validates them (https base URL, a trailing `/v1/ingest` is trimmed; key = 32 bytes as unpadded base64url, 43 characters; kid 1-32 of `A-Z a-z 0-9 _ -`, default `v1`), writes `Assets/Resources/EvergroveTelemetry.json` (git-ignored) with app id `com.streamentry.evergrove`, environment `production` for `release-candidate` and `development` otherwise, and policy `default_on`, and deletes it in the build's `finally`. The key is never logged. |
| Run time | Without that resource nothing is created, stored or sent and the switch is hidden, so dev builds and forks stay dark. With it, the first launch turns on with no prompt: a random install id (UUID v4) and `first_open`. Editor and Development players always report `development`. |
| Settings | Menu → settings panel, a round token after the other setting toggles with one line under it. Off cancels the send in flight, wipes the queue and install id and stores an opt-out marker, so it stays off across launches. On again creates a new install id and `first_open`. |

There is no consent prompt or onboarding screen, and none was ever built. The client keeps an `opt_in` policy (off until switched on) for parity with `shared/foundry-telemetry/telemetry_core.gd`; Mosselora's build step always writes `default_on`.

## What it sends

`first_open`, `session_start`, `active_day` (UTC rollover while open), `session_end` with `duration_seconds`, `telemetry_queue_loss` with `dropped_count`, and `puzzle_complete` with `level` = the numeric round. App id `com.streamentry.evergrove` (the stable store id, for playtest and store builds alike), environment, platform, app version, OS major.minor, device class (`mobile`/`desktop`/`web`) and a culture name such as `en-US`. Random install, session and event UUIDs; no `deviceUniqueIdentifier`, advertising id, device model or name, no garden content, names, dates or text. HTTPS plus an AES-GCM envelope to `telemetry.runlumi.app` (our own server on Cloudflare), which stores a country derived from the request and never the IP address or user agent. Raw events are kept 90 days, then daily aggregates. Allowlists, queue bounds (500 events, 256 KiB, 7 days), retry and opt-out wipe are in `Assets/Scripts/Core/TelemetryClient.cs`; same contract as the GDScript port in `shared/foundry-telemetry/`.

Store answers: Apple App Privacy "Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID)", Data Used to Track You: none. Google Play Data safety: App activity (App interactions) and Device or other IDs, collected, not shared, encrypted in transit; the player deletes them by switching the setting off (device data is deleted; server data expires after 90 days).

Android: `ProjectSettings` sets `ForceInternetPermission: 1` and the build sets `PlayerSettings.Android.forceInternetPermission = true`, so the release manifest declares `INTERNET`. iOS needs nothing beyond HTTPS (ATS default).

## Why a managed AES-GCM

The service takes an AES-256-GCM envelope. Unity Mono and IL2CPP cannot be assumed to support `System.Security.Cryptography.AesGcm` (WebGL certainly not), so `TelemetryGcm.cs` builds GCM from plain `Aes` in ECB mode (CTR plus GHASH). It is tested in a plain .NET 8 run against NIST test cases 14 and 16, OpenSSL vectors of nine lengths, the cross-SDK wire vector from the telemetry repo, and the platform `AesGcm` on a 1234-byte message.

## Tests

`TelemetryDefaultOnTests` (was `TelemetryOptInTests`): default-on first launch, opt-out kept across three restarts with nothing on disk but the choice, on again with a new id, darkness without config, the `opt_in` policy, allowlists, queue, retry, and source audits (no define, first-party endpoint only, switch in Settings, build step stages and deletes the config and never logs the key, `INTERNET` declared). `NoSignupWallTests` pins no account wall, no third-party analytics or ad SDK, and `MosseloraTelemetry.cs` as the only shipping network code. `tools/verify_evergrove_project.py` checks the same statically.

## Turn it on for a test build

```bash
TELEMETRY_ENDPOINT=https://telemetry.runlumi.app TELEMETRY_KEY=<ingestion key> \
EVERGROVE_BUILD_CHANNEL=development  bash tools/evergrove_unity_local_preflight.sh Android
```

Check the app appears in the service's `/v1/apps` list with the admin token, then delete the test install with `POST /v1/delete-install`.

## Verified here, not verified here

Verified: `dotnet run` of `Tests/Evergrove.Core.Tests.csproj`; the static checks above. **Not verified:** a Unity Editor import or player build of this revision, `Aes` ECB under Mono or IL2CPP on a device, `UnityWebRequest` on iOS and Android, the merged Android manifest, lifecycle callbacks, the switch on a phone, and the live endpoint.
