# Native Bridges (StoreKit Review & Google Play In-App Review)

> **Verification status:** Source templates prepared; **native iOS Xcode compilation, Android Gradle plugin packaging, and physical-device verification remain pending** on a Mac with Xcode and full Android SDK.

## Files
- `ios/StoreKitReviewPlugin.swift` — minimal Apple `StoreKit` (`AppStore.requestReview` on iOS 16+, `SKStoreReviewController.requestReview` on iOS 15) singleton exposed to GDScript as `"StoreKitReview"`. Zero third-party dependencies, zero network/analytics collection.
- `android/PlayInAppReviewPlugin.kt` — minimal Google Play Core In-App Review (`com.google.android.play:review`) Godot 4 Android plugin singleton exposed to GDScript as `"PlayInAppReview"`. Zero ad IDs, zero tracking.

## Compliance Rules (from `AGENTS.md`)
- Only invoke `request_review()` after `review_bridge.gd` atomically reserves an attempt (`3+` completed rounds across `3+` distinct local days, natural idle pause, max `1` per release and `1` per `120` days).
- Never retry on dismissal, suppression, or failure.
- Never show custom rating prompts or filter by positive sentiment.
