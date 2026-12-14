# Mosselora usage telemetry (opt-in, compiled out by default)

**Status (2026-12-14): implemented in source, not enabled, not approved for any store build.** [Measurement decision 2026-11-24](specs/proposals/measurement-decision-2026-11-24.md) still says store builds rely on platform aggregate analytics only; option D (a first-party endpoint) needs founder approval and a privacy review first. This code exists so that decision can be made on real behavior, not so that it is made for you.

## How it stays off

| Layer | Default | What turns it on |
|---|---|---|
| Code | `Assets/Scripts/Unity/MosseloraTelemetry.cs` is wholly inside `#if EVERGROVE_TELEMETRY`; the one call site in `EvergroveApp.Board.cs` is too. A default build has no lifecycle hook, no `UnityWebRequest` call and no config from it. | A build that defines `EVERGROVE_TELEMETRY` |
| Build | `Assets/Editor/EvergroveTelemetryBuild.cs` does nothing unless `EVERGROVE_TELEMETRY_ENDPOINT` (https) and `EVERGROVE_TELEMETRY_KEY` (the shared ingestion key, never the operator token) are in the build environment. Then it writes `Assets/Resources/EvergroveTelemetry.json` (git-ignored), adds the define for that build only and deletes the file afterwards. `EVERGROVE_TELEMETRY_KID` defaults to `v1`. | Both variables |
| Run time | Even then, nothing is stored or sent until `MosseloraTelemetry.SetConsent(true)`. Missing or invalid config destroys the component. | An explicit player choice. **No consent screen exists yet.** |

`TelemetryOptInTests` fails if the glue file escapes the define, if another Unity script reaches it outside the define, if `ProjectSettings.asset` defines it, or if the generated config is not git-ignored. `NoSignupWallTests` (the existing no-network audit of shipping Unity code) now treats `#if EVERGROVE_TELEMETRY` like the development-only regions it already skipped; that is the only change to an existing guard.

## What it sends

`first_open`, `session_start`, `active_day` (UTC rollover while open), `session_end` with `duration_seconds`, and `puzzle_complete` with `level` = the numeric round. App id is `Application.identifier` lowercased (`com.streamentry.evergrove` for the store build). Metadata: platform, app version, OS major.minor, device class (`mobile`/`desktop`/`web`), culture name such as `en-US`. Random install, session and event UUIDs; no `deviceUniqueIdentifier`, advertising id, device model or name. Allowlists, queue bounds (500 events, 256 KiB, 7 days), retry and opt-out wipe are in `Assets/Scripts/Core/TelemetryClient.cs`, with the rules and examples in `shared/foundry-telemetry/README.md` (same contract, GDScript port).

## Why a managed AES-GCM

The service takes an AES-256-GCM envelope. Unity Mono and IL2CPP cannot be assumed to support `System.Security.Cryptography.AesGcm` (WebGL certainly not), so `TelemetryGcm.cs` builds GCM from plain `Aes` in ECB mode (CTR plus GHASH). It is tested in a plain .NET 8 run against NIST test cases 14 and 16, OpenSSL vectors of nine lengths, the cross-SDK wire vector from the telemetry repo, and the platform `AesGcm` on a 1234-byte message.

## Turn it on for a test build

```bash
EVERGROVE_TELEMETRY_ENDPOINT=https://telemetry.runlumi.app EVERGROVE_TELEMETRY_KEY=<ingestion key> \
EVERGROVE_BUILD_CHANNEL=development  bash tools/evergrove_unity_local_preflight.sh Android
```

Then call `MosseloraTelemetry.SetConsent(true)` from a dev tool or a consent screen you add; check the app appears in the service's `/v1/apps` list with the admin token. Delete the install with `POST /v1/delete-install` afterwards.

## Before a store build may use it

1. Founder approval of measurement option D and a recorded privacy review.
2. A consent screen reachable in one or two taps from settings, with copy in all shipped locales (English only today, see `LocaleShippingPolicy`), "Not now" as the default and a visible switch to turn it off again.
3. Update the in-app line "No tracking by default" (`EvergroveApp.Research.cs`), `site/src/pages/privacy.astro`, the privacy source review, Apple App Privacy and Play Data Safety answers, and read the merged Android manifest: Unity's Auto internet setting (`ForceInternetPermission: 0`) adds `INTERNET` when code references `UnityWebRequest`, and the existing `WorldClient` already does, so confirm what the current binary declares before and after.
4. A real-device run: automatic discovery on the server, dedupe, offline recovery, background and resume, opt-out, queue bounds. None of this has been done.

## Verified here, not verified here

Verified: `dotnet run` of `Tests/Evergrove.Core.Tests.csproj` (includes `TelemetryOptInTests`); the whole `Assets/Scripts` tree and the Editor build scripts compile against the Unity 6000.3.0f1 Android player assemblies with and without `EVERGROVE_TELEMETRY` (0 errors), and the default compile contains no `MosseloraTelemetry` type. **Not verified:** the Unity editor import, `Aes` ECB under Mono or IL2CPP on a device, `UnityWebRequest` on iOS and Android, lifecycle callbacks, and the live endpoint.
