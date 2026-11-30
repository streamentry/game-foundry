# Brief: A4 round 3 — finish the hierarchy (QA checklist A4)

Round 2 (`A4_ROUND2_BRIEF.md`, read it first: its hard rules and method still apply) moved
most games to a clear screen. A final strict review failed the games below for the remaining
reasons. Use ONE convention everywhere so reviewers do not flip-flop:

## The convention

- **Pad games** (a number, letter or word pad): the pad is the one filled group. Nothing else
  is filled until a solve, when Next may be filled.
- **Board-input games** (you tap the board itself; no pad): the board is the primary input and
  nothing below it is filled before a solve. The action row is NOT three identical outlines:
  - **Undo** is the one *tonal* button: a soft fill in a light surface/accent-tint token, ink
    text, a 1 px border in the same ink as the outlines (so it reads in grayscale as the
    heavier one), same size as the others.
  - **Hint** and **Restart** are outline buttons (as now). Erase, if present, is outline too.
  - Hint is never the filled primary (a help button must not look like the main action).
- **Navigation** (Previous / Next / Today's board) sits in ONE quiet text row, evenly spaced,
  never one item alone on its own line. Copy this challenge / Practice / other extras go into
  a second quiet text row under it, or stay text-style; never a bordered full-width button.
- **Lines under the board**: the progress count, then at most one short help line on board 1.
  Delete filler ("Every change can be undone.", "Undo and Restart are always available.",
  "Undo also reverts Restart.") and any sentence that repeats the rule paragraph.

## Report back
Per game: what changed (two or three sentences), which strings changed, tests and scans.

## Round 4 addendum (applies to every game you touch)

- **Undo is the one tonal button in every game**, pad games included. Every other utility
  button (Hint, Erase, Restart, Redo) is an outline of the same size. Never two fill colours in
  the utility row, never a full-width utility button.
- **Order:** Undo, (Redo), (Erase), Hint, Restart — Restart always last, never next to Undo.
- **Status under the board is plain text** (no filled card), one line: progress count, then a
  message only when there is one.
- **Disabled navigation** must stay legible: ≥ 3:1 contrast against its background (test it
  with the same contrast helper the game's `tests/test_contrast.gd` uses, or compute it), and
  look unavailable by weight or an outline-less, muted style, not by near-invisibility.
