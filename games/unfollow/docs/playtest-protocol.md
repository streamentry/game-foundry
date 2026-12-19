# UNFOLLOW — uncoached playtest protocol (M1, five sessions)

Status: ready, **not run**. Nothing in this file is evidence until a session is recorded below. It implements the first step of [VALIDATION.md](../VALIDATION.md) and the M1 gate in [ROADMAP.md](../ROADMAP.md).

## What this answers

1. Do people understand the first action (hold the street to walk) with no help?
2. Do they find and use **Let go** without being told?
3. Does the pressure/release choice feel like a decision, or like tapping a button whenever it lights up?
4. Do they choose another walk on their own?
5. Is anything uncomfortable, unreadable or too fast for adults 40+?

## Who

Five adults who have not seen the game, recruited across age bands. Aim for **at least one in each of 40–49, 50–64 and 65+**, and record the band each player picks (never a birth date). Do not generalise one band's result to all adults 40+. No payment or reward tied to replaying.

## Build and settings

- Use the CI web artifact from the PR head (`unfollow-web-playtest`), served with `python3 serve.py` on the facilitator's laptop, or the iOS simulator build. Note the build in the sheet.
- Facilitator-only settings go in the page URL and are never shown to the player:
  - `?log=1` turns on the local event log (console lines `UNFOLLOW_EVENT {...}`; native builds also write `user://unfollow_events.jsonl`). This local log is never sent; the separate anonymous usage statistics can be turned off in Settings.
  - `&age=40-49`, `50-64` or `65+` stamps the band on each event. Anything else is recorded as `unrecorded`.
  - In `run_ended`, `freed` includes `freed_at_end` (people still following when the walk ended, freed then; D015). People freed by the player's own choice = `freed - freed_at_end`; `releases` counts only chosen Let go moments.
  - `&variant=A|B|C` picks the release rule: **A** manual Let go anytime (default), **B** Let go only inside the four glowing gathering places, **C** people leave on their own once attention builds (no button).
- Example: `http://127.0.0.1:8000/?log=1&age=50-64&variant=A`.
- Sessions 1–5 use **variant A**. Variants B and C are for the follow-up comparison, only if A shows the "spam" or "no decision" problem; then run equal seeds in a randomised order across players.

## Script (about 10 minutes)

1. Consent: "We are testing the game, not you. Think aloud if you like. You can stop at any time. I will take notes but not record your face or voice unless you agree."
2. Hand over the device/laptop with the game on the first screen. Say only: **"Please play this as you would at home. I can't help while you play."**
3. Do not explain controls, goals, the attention bar, Let go, or pause. If asked, reply "What do you think it does?" If they are stuck for 60 seconds, note it as **blocked** and give one hint: "Try touching the street."
4. Let them play until they stop on their own or 8 minutes pass. Note every walk start, Let go, pause and replay.
5. Afterwards ask, in this order, without leading:
   - "What was going on in the game?"
   - "What did the button at the bottom do? When did you press it?"
   - "Was anything hard to read, hard to press or too fast?"
   - "How fun was it, from 1 (not at all) to 5 (very)?"
   - "Would you play it again tomorrow? Why or why not?"
   - "Did anything feel uncomfortable or disrespectful?"

## Results sheet (one row per player)

| # | Date | Build / commit | Device | Age band | Variant | First action unaided? (Y/N, seconds) | Found Let go unaided? (Y/N, seconds) | Releases in walk 1 | Pressed Let go only when it lit up? (Y/N) | Voluntary walk 2? | Voluntary walk 3? | Fun 1–5 | Confusion (quote) | Discomfort (quote) | Readability / touch issues | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | A | | | | | | | | | | | |
| 2 | | | | | A | | | | | | | | | | | |
| 3 | | | | | A | | | | | | | | | | | |
| 4 | | | | | A | | | | | | | | | | | |
| 5 | | | | | A | | | | | | | | | | | |

Paste each player's `UNFOLLOW_EVENT` lines under their row number in a private notes file, not in Git.

## Reading the result (gates from VALIDATION.md, proposed, not benchmarks)

Five sessions are directional only; they decide whether to fix, change one core rule, or proceed to the 30-adult study.

- **Fix before anything else** if fewer than 5 of 5 start walking unaided within 60 s (target ≥90% understand the first action), or anyone hits a readability, touch or comfort problem.
- **Change one core rule** (try variant B or C, not more content) if most players release whenever the button lights up without describing any trade-off, or nobody describes pressure as a choice.
- **Proceed to the 30-adult study** only if at least 4 of 5 voluntarily start a second walk (study targets: ≥70% replay once, ≥50% a third walk).
- **Stop rule (from ROADMAP.md):** if replay fails, change one dimension and retest; stop after the second failed core variant.

## Privacy

No account, no ads. The build sends anonymous usage statistics unless switched off in Settings; playtest event logs stay on the test device and are opt-in. Record age band only, never names in the sheet. Recordings only with explicit consent, stored outside Git.
