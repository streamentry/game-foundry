# Playtest and device kit · 2026-12-01

The QA audit stands at 72 of 99 (`godot-catalog-audit-2026-11-29-r2.md`). Every open check
needs a person, a phone or the account owner. This kit turns each into steps you can run, and
says which notes close which check. Record results in a copy of
`templates/playtest-session.md`, one file per session, named
`docs/qa/<slug>-playtest-<yyyy-mm-dd>-<initials>.md`.

Play the next build (1.0.2, with the round-3 screens). Builds 4 and 8 have the old layout and
Quiet Camp's misaligned column numbers.

## A. Five unguided sessions with adults 40+ (H2, H3, C5, X5, Q2, G7, L7)

**Who:** five adults who play phone games and have not seen the game. Spread them across the
bands: at least one 40–49, two 50–64, one 65+. Note each person's band, phone and whether they
wear reading glasses. Ask for consent to take notes; record no names in the repo.

**What:** start with Kakuro Compass and Good Eye (the first audit's recommendation), then rotate
other titles so each game gets five sessions over time.

**How (15 minutes per game, per person):**
1. Hand over the phone on the game's launch screen. Say only: "Play this however you like for
   15 minutes. Think out loud if you can. I can't help, but I'm listening."
2. Do not explain anything. Start a stopwatch when they first touch the screen.
3. Note the time of the **first solved board** (H3 needs under 2 minutes for board 1).
4. Note every place they hesitate for more than 10 seconds, what they tap, and what they say.
5. Note how long each board takes, start to solve (G7 wants 1–5 minutes; L7 uses the median).
6. After 15 minutes, ask three questions and write the answers in their words:
   - "What does it mean to solve a board?" (H2: 4 of 5 must say it correctly.)
   - "Why would you play this, if you would?" (C5: count fun, relaxation, mental challenge,
     problem solving; at least two must come up.)
   - "Would you play it again tomorrow?" (Q2: 4 of 5 yes.)

**Then (Q3):** list every issue at least two people hit, fix it, and re-test it with one new
person. Q1 is the same session run by someone other than the builder, on levels 1–10 and three
random later levels.

## B. Device pass (T1, T2, T6, S2, S3, R2, P1)

Use one mid-range iPhone (for example an iPhone 12 or SE 3) and one mid-range Android phone.
Install from TestFlight and the Play internal track.

| Check | Do | Record |
|---|---|---|
| T1 Launch < 3 s | Force-quit, then tap the icon with a stopwatch running; stop when the board can be tapped. Three tries per game; take the median. | Median seconds per game and phone model. |
| T2 Smooth | iPhone: Xcode Instruments, Animation Hitches, while solving a board and tapping fast. Android: Profile GPU Rendering bars. | Any frame over 50 ms after a tap; screenshots of the trace. |
| T6 Real device | Launch, play, solve, send to background, reopen, check the board resumed. | OS version, pass/fail per step. |
| S2 Sound | Sound on, volume at 50%: place, clear, error, solve. Is the solve sound the most satisfying? Nothing plays before the first tap? | One line per game. |
| S3 Haptics | Vibration on: placement is light, solve is distinct; the switch turns both off. | One line per game. |
| R2 Apple recording | On the iPhone, use the screen recorder: launch, play board 1, use a hint, solve, show the settings. 60–90 seconds. | The file, linked from the App Review notes. |
| P1 Low storage (optional) | Fill the phone until under 200 MB is free, play and solve, reopen. | Progress kept, yes or no. |

## C. Owner steps in the store consoles (C3, O4, O5, O6, R3, R5, R6, Z3, D3, H7)

- **C3 Search demand:** in Apple Search Ads, look up popularity for each game's genre term (the
  list is in `tools/store_catalog/competitors.py`, `TERMS`). Record the number and date in
  `docs/research/`.
- **O4:** the six new subtitles in `games/<slug>/docs/store/en-US.json` go live with the next
  version's metadata.
- **R5, R6:** create the 19 missing Play Console apps, then the content-rating questionnaire,
  target audience, and trader and export declarations for each (Apple's are done through the
  API).
- **R3 Apple 4.3:** decide between 33 separate apps and bundles
  (`docs/research/apple-4.3-consolidation-options-2026-11-29.md`).
- **Z3:** a native speaker reviews the store text for the launch market plus the next two.
- **O5, O6:** after launch, a 15–30 s preview video (first 3 s a solve) and a Product Page
  Optimization test of icon and first screenshot.
- **D3, H7:** the games collect no data by design. A level funnel needs either an
  analytics SDK (a privacy and store-label change) or App Store Connect's own retention data.
  This is your decision.
- **X3:** the VoiceOver and TalkBack pass waits for a stable Godot 4.8 with AccessKit on mobile.
