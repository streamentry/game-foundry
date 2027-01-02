# Spare Buttons: design and brief

Queue rank 141, idea IR-565 ("Lines 98 / Color Lines"). Built by the launch-factory task, 2027-01-02. **Demand not validated. Age fit not validated. Name not cleared as a trademark.**

## Brief, written before the code

| | |
| --- | --- |
| User | An adult of 40 or older who played the five-in-a-row ball game on an old PC or phone and wants a quiet one they can stop at any moment. Nobody of that age has been observed. |
| Job | Move one piece at a time, make lines of five, keep the board from filling. |
| Search phrase (US) | `color lines game` |
| Category | Games, Puzzle |
| Price | Free, no ads, no purchases, no account |

**Rivals**, by listing and recent reviews only, read 2027-01-02 on the US App Store. Nothing was installed or played.

| App | Ratings | Last update | Link |
| --- | --- | --- | --- |
| Line 98 ™ (VM Mobile Team) | 642 at 4.5 | 2026-04-07 | https://apps.apple.com/us/app/id1128209648 |
| Color Lines - Match Balls (AkaTek) | 457 at 4.2 | 2024-12-19 | https://apps.apple.com/us/app/id401040005 |
| Lines - Color Balls (Pham Thi Kim Dung) | 160 at 4.8 | 2026-08-10 | https://apps.apple.com/us/app/id641019625 |
| Aero Lines - Classic 98 | 127 at 3.7 | 2016-04-07 | https://apps.apple.com/us/app/id463215282 |
| Color Lines (Lines 98) Classic (A. Kulakov) | 3 at 4.3 | 2022-10-20 | https://apps.apple.com/us/app/id1376430047 |

**What comes back in their reviews** (1 to 3 stars; 200 newest reviews of Color Lines, 87 of Aero Lines, fewer for the others; much of it is years old): advertisements that break the train of thought or open the App Store; redesigns that lose the high score; colors that are hard to tell apart; no undo, or undo behind an advertisement; taps that seem to do nothing because the way is blocked; unclear rules.

**Where we aim to be better, each checked by a test in this build:**

1. Picking up a button marks every square it can reach, so a blocked square is seen before it is tapped.
2. Every kind has its own outline and hole pattern, so color is never the only cue.
3. The three buttons that come next are shown with their kind and their square before you move.
4. Take back returns the exact tray, the same three coming buttons included, and does not cost anything. Best scores with and without take-backs are kept apart.
5. Saved after every move; no advertisements, no purchases, no account, no timer.

**Where rivals lead or may lead:** online leaderboards, more board sizes and themes, years of ratings. Several already offer undo, autosave or patterned balls. No claim is made that no rival marks reachable squares or shows where pieces land: their play was not tried.

**Stop condition:** 30 days after going live, fewer than 30 first downloads on a store: do not expand it.

**Closest of our own games:** none plays this way. Marble Fork (peg jumping) and Ten Pair Table (clearing pairs) share only "clear the board". No screen, level data or art is reused from another game; the shared kits (display, feedback, telemetry, review, languages) are.

**Queue ranks 126 to 140, passed over on a desk screen of US search results (2027-01-02):** 126 pulley puzzle and 138 stained glass, no direct rival or complaint found; 127 Hex, 130 Fox and Geese, 132 Bagh-Chal, 135 Fanorona, 137 Konane, 140 Surakarta, the rated rivals have few ratings (most under 40) or the field is full of new listings with none; 128 composer quiz, needs licensed recordings; 129 ice sliding, results are mostly other puzzle types and no recurring complaint; 131 row sliding, same gesture family as our Sliding Tiles; 133 cross-stitch, needs pictures at a volume this machine cannot make well; 134, 136 and 139, crowded by apps with tens of thousands of ratings.

## Feel

**The spare-button tin has tipped over on the sewing table.** Sort them: five or more of a kind in a line and a thread runs through them and they go onto the card. The voice is a calm neighbor at the next chair: short, dry, kind.

## Rules

- A square tray. Buttons of several kinds. A game starts with five on the tray.
- Tap a button, then a marked square. It slides along free squares, up, down, left and right; it cannot jump or move diagonally.
- Five or more of one kind in a straight line (across, down or diagonal) are sewn onto the card and leave the tray.
- If your move sewed nothing, the three announced buttons arrive on their chalk marks. Then the next three are announced.
- A marked square that is no longer free when the buttons arrive sends that button to another free square.
- A tray swept clean by a line gets the three coming buttons at once.
- Buttons that arrive can complete a line too; it is sewn.
- The game ends when no square is free.
- Points: a line of 5 gives 10, 6 gives 12, 7 gives 18, 8 gives 28, 9 or more 42. Lines sewn at once add up.
- A card holds 20 buttons. A full card is a small milestone; the next card starts.

## Trays

| Tray | Squares | Kinds | Where |
| --- | --- | --- | --- |
| Small | 7 x 7 | 5 | every phone |
| Wide | 8 x 8 | 6 | every phone |
| Classic | 9 x 9 | 7 | only where a square is at least 44 points: tablets |
| Today's tray | 8 x 8 | 6 | from the date alone: the same start and the same kinds in the same order; where later buttons land depends on the moves |

## Looks

- Tailor's table: denim cloth `#1E3450`, linen squares `#E9E1CF`, chalk `#F7F3E8`, red thread `#C2413B`, brass `#C9A24B`. Text on cloth is chalk; text on linen is ink `#1B2433`.
- Type: Fraunces for the name and numbers (OFL), Atkinson Hyperlegible for everything read (OFL).
- Seven buttons, each its own outline and holes: coral **round** with four holes, cobalt **square** with four, green **flower** with two, mustard **hexagon** with three, plum **toggle** (horn capsule) with two slots, charcoal **triangle** with three, rose **heart** with two.
- Signature moment: a red thread runs through the finished line, then the buttons lift to the card at the top. The card marks each one with the same red cross-stitch, whatever its kind, and stays full until the next button goes on.
- Motion: slide along the path (55 ms a square, 0.45 s at most), then the stitch and lift (0.5 s). Reduce motion jumps to the end state.

## Screens

Play screen: header (name, "?"), card strip (the card filling, score, best), the three coming buttons, the tray, and three keys: Take back, Hint, New tray. Rules, key and settings sit behind "?". No instruction paragraphs on the play screen; one status line that changes with play.

## Help, hints, review, nudges

- "?": three illustrated rules, a key of the seven buttons and the marks, "Why?" for the last hint, settings.
- Hint: shows the move on the board first; the reason is one tap away.
- Review request: filled cards and full trays are counted; asked only after a full tray, once they fall on three distinct days, once per version (shared kit gate).
- Return nudges: a bank of hand-written lines tied to the tray left unfinished. **Not sent**: no notification bridge in this build. The lines have not been read by a person.

## Age fit, ads, data

Large targets (44 points and more), readable type, Larger text, High contrast, Reduce motion, sound and vibration switches, color never alone. Anonymous usage statistics as in every game, with a switch. Nothing else leaves the phone.
