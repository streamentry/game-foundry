# DESIGN.md: The Difficult Guest

## Positioning

A small tea-stall conversation game about listening. The player is a tea seller, not a therapist. Guests bring complaints; the player decides whether to answer the complaint or the worry under it. The game shows what each choice does and does not claim to fix anything about the guest or the player.

## Three adjectives

- **Unhurried**: the stall is quiet, typing is slow by default, and nothing forces a reply.
- **Honest**: the witty replies are sharp and visible, so the cost of cutting someone down is felt, not hidden.
- **Specific**: each guest has an original name, a role and a worry; no stock characters.

## Palette

| Token | Hex | Intent |
| --- | --- | --- |
| Paper (surface) | `#F6F0E4` | Warm cream background; body text ink on it aims well above 4.5:1. |
| Ink (text, outlines) | `#22203A` | Primary text and shape outlines; highest contrast on paper. |
| Counter | `#C9B79B` | Shape-only surface; never carries text. |
| Empty cell | `#D8CCB6` | Unfilled openness cell; paired with a border, not colour alone. |
| Listen edge | `#2E6F6A` | 2 px border for Listen replies; with the "Listen:" prefix. |
| Listen fill | `#DCEBE6` | Listen reply background. |
| Witty edge | `#A4561A` | 4 px border for Witty replies; with the "Witty:" prefix. |
| Witty fill | `#F3DDBF` | Witty reply background, the highlight that keeps the tempting option visible. |
| Storm cell | `#A4561A` | Far-left openness cell for a walk-out. |
| Guest | `#4B4870` | Silhouette; mouth shape (smile or flat line) carries the mood. |

Colour never carries the meaning alone: Witty and Listen replies differ by prefix text and border weight, the threshold by a diamond, the pointer by a triangle, and mood by mouth shape.

## Type sizes

- Title: 30 px.
- Body, guest lines, replies, buttons, ledger: 22 px minimum.
- Reply buttons: 96 px tall, so three lines of text fit without clipping.
- Action buttons (tea, next, pace, restart): 60 px tall.
- Margins: 16 px around the scroll column.

## Signature interaction

The Witty reply is always on screen. It is styled as a highlight, with a thicker border and a warmer fill, so the reader sees it and chooses. The Listen reply is calmer but the same size. A guest reveals only through listening: the openness meter rises on listening replies and falls on reactive ones.

## Accessibility notes

- Every button is at least 48 px tall; the scene test checks this.
- No timers. Typing is paced by the player's Pace setting; tapping the guest's line finishes it.
- Replies are never disabled or hidden by time; the only time-dependent visual is the typed line.
- Text is plain adult English, short sentences, no jargon.
- Not validated with adults 40+ or with screen readers. Reply buttons carry `accessibility_name`; full support is not verified.
- The game makes no claims about mood, stress, cognition, mental health or emotional regulation.
