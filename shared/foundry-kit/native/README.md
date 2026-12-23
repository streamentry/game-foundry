# Store review request

Asks the App Store or Google Play to show its own review prompt. When to ask is decided by `review_gate.gd`; the store decides whether anything appears.

| Part | What it does |
|---|---|
| `ios/foundry_review.m` | GDExtension that registers the singleton `StoreKitReview`. Calls `SKStoreReviewController`. No third-party code |
| `ios/gdextension_interface.h` | Written by the pinned Godot 4.7.2 (`--dump-gdextension-interface`). Replace it when the pin changes |
| `ios/build.sh` | Builds the framework below from the source |
| `foundry_review/` | The add-on each game gets: the iOS framework, and an export plugin that adds `com.google.android.play:review` to Android builds |
| `../review_android.gd` | Calls Google's library from GDScript |

Add it to a game with `python3 tools/sync_foundry_kit.py --review <slug>`.

## Verified, 2026-12-23

- The extension registers and its method returns a bool, in desktop Godot 4.7.2 with a test build of the same source.

## Not verified

- The prompt on a real iPhone or Android phone. Apple shows it in development builds; TestFlight builds never show it. Google shows it only for builds installed from Play.

On desktop, Godot prints "No GDExtension library found" for this add-on when a project opens. That is expected: the library exists only for iOS.
