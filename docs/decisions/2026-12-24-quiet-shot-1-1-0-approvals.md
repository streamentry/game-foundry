# Quiet Shot 1.1.0: owner approvals for the App Store (2026-12-24)

Asked in chat to approve three points for Quiet Shot 1.1.0, the owner answered "Approve all three". This covers version 1.1.0 of this game on the App Store only. It does not cover Google Play, a later version or another game.

1. **App Privacy label:** change "Data Not Collected" to Device ID and Product Interaction, used for analytics, not linked to the player, no tracking.
2. **Encryption answer:** the owner confirms that the game uses only Apple's own encryption on iPhone. The build declares `ITSAppUsesNonExemptEncryption` false.
3. **Discovery release check waived once.** `python3 tools/check_discovery.py --release quiet-shot` still fails: no measured search demand, no native review of the store text, no public page review, no install, return or cohort targets. That work was not done and is not passed. The question named search demand, native review and install targets.

**iPhone run:** the owner played build 1.1.0 (10) from TestFlight and said "It plays well". The phone model and iOS version were not stated.

**Submission:** asked separately, the owner answered "Remove and submit" (2026-12-24). The two old 6.5-inch pictures were removed and 1.1.0 (10) was submitted to App Review at 20:05 (+07:00).
