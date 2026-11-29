# DESIGN.md: The Gateless Gate

## Positioning

A quiet puzzle about turning the wrong instinct into the right move. Six rooms, each a paradox you solve by
doing less, stepping back, or waiting. Original riddles and layouts only. It makes no claim about mood, health,
memory or thinking ability; it describes what the player does.

## Three adjectives

- **Spare**: one board, five squares wide, and a few verbs.
- **Patient**: nothing is timed against the player; waiting is a legitimate move.
- **Honest**: refused moves say why, and hints arrive only after real trying.

## Palette

| Role | Hex | Intent |
| --- | --- | --- |
| Paper (background) | `#F6F1E7` | Warm off-white, low glare |
| Ink (primary text, borders) | `#26302E` | About 12:1 on paper |
| Muted text (secondary) | `#4D5752` | About 6.7:1 on paper |
| Floor | `#FFFDF8` | Lightest surface for board cells; ink on floor about 13:1, figure about 7.6:1 |
| Wall | `#3E4A46` | Strong solid shape, not colour alone |
| Gate open | `#E9C46A` | Paired with a framed outline; shut shows a cross instead |
| Gate shut | `#8E2F2F` | About 8:1 on floor; paired with a cross, never colour alone |
| Figure | `#1F5C55` | Teal figure with white outline; seated shape differs |
| Guardian | `#8A4B2A` | Triangle silhouette |
| Stillness ring | `#1F5C55` on `#D8CDBB` track | Ring fill is paired with a numeric countdown |

## Type sizes

- Title 30 px; all other text 22 px minimum, including buttons.
- Buttons at least 56 px tall, full width within their cell.
- Body text wraps; the screen scrolls vertically and never scrolls sideways.

## Signature interaction

The **counter-intuitive press**. Each room punishes the obvious move with a visible refusal:
pushing at a closed gate, grasping a staff while the guardian watches, pressing into a mirror, opening a chest
you were meant to leave alone, or searching for a door that is already behind you. The fix is always a verb
the player must choose on purpose: SIT, PUT DOWN, WAIT, or walking away.

Room 4 (The Mirror) makes the mirror a real barrier, not just reversed directions. While the glass is up, a
reflected wall line blocks the whole room and every direction is turned round, so the exit cannot be reached by
any press except SIT. SIT clears the glass and the wall together. The reflected wall is drawn as a faint
translucent fill with an ink outline, and its refusal text names the glass, so the state is legible without colour.

## Accessibility notes

- Shape and text carry every state; colour is a second cue.
- No timer pressure. The stillness ring fills at a visible rate, with a numeric countdown and a Slow pace option.
- All buttons are large and labelled in capitals; the board is also tappable.
- Refused presses do not reset the stillness count, so a stray tap does not undo progress.
- Hints are offered after six accepted moves or 45 seconds, and never reveal the full solution on the first hint.
- Disabled button text is about 3:1 by design (disabled controls are exempt), so the reason a control is off is always shown in the status text.
- Still to verify: contrast measurements against the final rendered output, reduced-motion review, and screen
  reader labels for the custom-drawn board.
