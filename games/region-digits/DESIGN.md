# Region Digits: design

Queue rank 24, idea IR-118 ("Suguru / Tectonic"). Built by the launch-factory task, 2027-01-02 and 2027-01-03. **Demand not validated. Age fit not validated. Name not cleared as a trademark.** Brief, rivals and stop condition: [docs/brief.md](docs/brief.md).

## Feel

**A cabinet maker's bench with one marquetry panel on it.** Each region is a piece of veneer. It starts raw and pale; when its digits are right it is polished, and a gleam passes over it once. The voice is the cabinet maker's: short, calm, exact. No praise, no streaks, no countdown.

## Who and what

Adults 40 and over who know logic grids. The job: finish a panel without guessing, and when stuck, learn the next step instead of being given the answer.

## The unconventional choice

The hint comes in three taps and teaches: first a frame around the square to look at, with dashed frames and letters on the squares that prove it; then the digit; then it is set. "?" holds the reason in words. Every shipped panel falls to these named steps alone, so no hint ever says "because that is the answer".

## Looks

- Felt `#D3E2DD`, paper `#F4F1E6`, walnut ink `#2B1A12`, walnut `#4A2E20`, boxwood `#F5E9C9`, brass `#B98B3A`, one lacquer red `#A8321F`.
- Six light veneers (maple, cherry, pear, oak, walnut, ash), painted for this game with an image model; no two neighbouring pieces share one, and the grain turns from piece to piece.
- Type: GFS Didot for the name and headings, Commissioner for everything read and for all digits (both SIL OFL).
- Given digits are round boxwood inlays with a brass rim. The player's digits are written straight on the wood.
- Color is never the only cue: pieces have dark joints, faults a zigzag, the chosen square a double frame, proof squares dashes, equal digits a ring.

## Screens

- **Bench:** drawers (left), name and place, "?" (right); the panel; one status line; five digits as loose boxwood discs, like the inlays; Undo, Erase, Notes, Hint as plain signs on the felt with spoken names, each explained behind "?". When the panel is finished, "Next panel" takes the place of the digits.
- **Panels:** today's panel, six drawers as swatches of their wood with a count, thirty panels each. Everything is open from the start.
- **How to play:** three drawn rules, the key of signs, the reason for the last hint, Settings.
- **Settings:** motion, sound, vibration, larger text, high contrast, statistics, privacy, language, backup and restore.

## Motion and sound

A finished piece: polish and gleam in 0.7 s. A finished panel: the gleam runs over all pieces. Reduce motion shows the end state at once. Touch is never blocked. Sounds and haptics come from the shared kit and can be switched off.

## Limits

Squares are at least 44 points on a 375 by 667 screen on the largest panel (7 by 8), Larger text on or off. Text is 16 px or larger; small notes are drawn at 14 to 15 px on the smallest phones. Digits on the darkest hundredth of every polished veneer keep 4.5:1.

## Review request and nudges

Finished panels are counted once each; the store's own request may follow a finished panel after three of them on three distinct days, once per version, after a pause with nothing pressed (shared kit gate). Nudges: a bank of 22 lines tied to a panel with at most eight empty squares. **Not sent**: no notification bridge in this build. The lines have not been read by a person.
