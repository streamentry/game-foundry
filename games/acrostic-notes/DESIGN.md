# Acrostic Notes — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the slow reveal of a hidden note — each answered clue lets a few more words of a lovely sentence surface, until you can read it whole.

## Why this game exists
Acrostic puzzles have devoted older solvers but almost no friendly mobile form. Ours: **mini acrostics with a beautiful revealed passage, linked letters that light up both ways, and a keyboard large enough to type comfortably**. Hypothesis only.

## 1.1.0: full acrostics (2027-01-02)
- **What changed and why:** 1.0 had twelve notes of three or four clues. The rivals' recent low reviews are about new ads, paid hints and puzzles running out, so 1.1.0 adds full acrostics, free: original passages, 8 to 16 clues, answers of 4 to 9 letters, and the first letters spell the passage's title. Built and checked by `tools/build_puzzles.py` (`tools/passages.txt`, `tools/clues.tsv`, `tools/fill.cpp`).
- **Writing into the note:** a tap on a space puts the cursor there and typing runs on along the note; a tap on a clue types into the clue. One letter, both places.
- **Marks:** the small letter over a space names its clue; pink is the clue in hand; a frame is where the next letter goes; a thick line is a wrong letter. The "?" sheet shows each.
- The twelve warm-ups keep their numbers, so saves of 1.0 open unchanged. A new player goes from the first warm-up to the first full acrostic.
- **Not done:** return nudges, in-game languages other than English, App Store banners.

## Fantasy & context
A handwritten note card tucked into a book: blush stationery, plum ink, a sprig of sage. Each puzzle reveals an original short line (not quotations under copyright). Sessions 3–7 minutes.

## First 30 seconds
1. Opens with the passage shown as blank letter slots on a note card. Coach: *"Answer a clue to reveal letters in the note above."*
2. Selecting a clue lights its answer slots and the linked slots in the note. Coach: *"Type with the keyboard — letters travel up into the note."*
3. Coach: *"Guess words in the note to help solve the remaining clues."* (Tapping a note slot selects its clue + letter.)

## Core loop & pacing
Pick clue → type answer (auto-advance letter cursor) → linked letters fly up to the note → partial words in the note suggest other answers → note completes → reveal moment. Check per clue on demand (marks wrong letters with a plum underline + "check this letter" text).

Finishing a clue selects the next open clue (wrapping), so typing can continue; solving the note keeps the selection. **Hint** (action row: Undo · Clear · Hint · Check) keeps the correct start of the selected answer, drops any wrong letters after it and adds the next correct letter (`rules.gd hint()`). It is undoable, never counted, scored or penalised, and disabled on a finished clue. A hardware keyboard works: A–Z type, Backspace removes, arrow keys move between clues, Enter checks; keys are ignored while a sheet is open.

## Retention (ethical)
Daily note + "Notebook" archive of collected passages (the reward is the passage itself — you can reread every note you've revealed). No streaks. The Notebook lists all 12 notes with "N of 12 notes kept": kept notes show the passage and Reread; unrevealed notes show only their word shape (letters as `·`, punctuation kept) and Open; the note in progress offers "Back to this note" so progress is never wiped; today's note is labelled in words.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `LINEN` | `#F4ECE6` | background + grain | |
| `CARD` | `#FFFAF6` | note card + clue panel | |
| `PLUM` | `#3F2342` | primary text, typed letters | 13:1 on CARD |
| `BLUSH` | `#EBC9C0` | selected clue wash, linked slots | PLUM on BLUSH 8.9:1 |
| `SAGE` | `#5E7A5A` | completed clue check, accents | 4.9:1 on CARD |
| `RULE` | `#D9C6C2` | ruled lines on the note card | |
| `MUTED` | `#6E5A6C` | slot numbers, secondary | 6.1:1 |

**Type:** Source Serif 4 (`games/difficult-guest/fonts/SourceSerif4-Variable.ttf`) for the passage letters (26–30 px) and clue text (18 px); Figtree (`games/slowstep/fonts/Figtree-Variable.ttf`) 600/700 for buttons, keyboard, labels.

**Layout:** title row + Menu; **note card** (CARD, 14 px radius, soft shadow, ruled lines) showing the passage as letter slots on lines, words separated by gaps, punctuation shown, slot number 16 px below each slot is too heavy → show numbers only for the selected clue's linked slots; **clue list** — cards "A · A warm drink (3)" with answer slots under each clue (≥44 px); selected clue BLUSH; completed clue gets a sage check + "complete"; **keyboard** QWERTY 3 rows, keys ≥44×52, backspace + Check on row 3.

**Iconography:** note card, sage sprig (drawn: a stem line with 3 leaf ellipses) on the card corner. App icon: blush note card with plum letters "A_R_" and a sage sprig.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Type letter | key `press`; slot `pop`; linked note slot `pop` 60 ms later | tap |
| Clue complete | clue `sweep` sage; its note letters glow BLUSH then settle | chime |
| Check finds errors | wrong slots `shake` | error |
| Note complete | note card lifts, letters `sweep` in reading order, the passage re-sets in full serif text (fade), sprig `pop`, `celebrate` blush/sage/cream, **Keep this note** (to Notebook) + **Next note** | solve |

## Key events (E2)
No detailed gameplay analytics are sent; these are the moments a future, consented measurement plan would name: first launch (coach step 0), note start (`level()`), note solve (`_ceremony()`), note left unfinished (another note opened), hint (`hint_letter()`), daily note (`daily()`), notebook open.

## Audio
Soft piano (generated).

## Accessibility
Slots named "Note letter 12, word 3: empty, from clue C"; clue state in words; keyboard 52 px; never color-only (complete = check + word). Note letters are 22 pt wide, so each **word** is one tap target (word width × 56 pt) that selects the clue of the nearest linked letter (`rules.gd nearest_linked()`).

## Copy voice
Warm letter-writer. "Clue C is complete." "The note is revealed."

## QA modes
`mid`, `win`, `menu`.

## Not doing
Copyrighted quotations, timers, ads.

## Open validation
Mini-format satisfaction vs full acrostic unknown; passage quality needs editorial review.
