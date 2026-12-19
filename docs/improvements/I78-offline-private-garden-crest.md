# Iteration 78: Offline Garden Crest (superseded in part, 2026-12-19)

> **Superseded, 2026-12-19.** The owner decided that every game sends anonymous usage statistics,
> on by default, with a "Share anonymous usage statistics" switch in Settings. The crest's former
> "Zero Telemetry Seal" and "100% Offline" privacy wording is retired: it is no longer true and must not
> be shown to players or used in store copy. What stays true: the game plays offline, has no ads and no
> account, and keeps progress on the device. `tools/execute_batch_76_to_85.py` now writes
> "Plays offline · No ads · No account". The crest text already in
> `games/evergrove/research/first-minute/index.html` and the site preview belongs to the Evergrove owner
> to change.

## Problem & Friction
Many modern mobile games breach player trust with trackers, forced ads, and data gathering, making adults 45+ skeptical.

## Game Design Solution
Reinforced trust commitments visibly inside the menu crest:
1. **Offline crest (was "Zero Telemetry Seal"):** A botanical crest states what stays true: plays offline, no ads, no account. It makes no claim that nothing is sent.
2. **Honest Respect:** Fulfills `vision.md` and `AGENTS.md` core principles of lasting dignity.

## Verification
- `npm test`: 10/10 passed (original run).
- `python3 tools/verify_evergrove_project.py`: Verified (original run).
