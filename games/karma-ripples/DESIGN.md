# Ripples design

## Positioning

A small, original village-square puzzle about cause and effect. A fixed 60-second loop shows how one person's reaction spreads to the next. The player can only place one small intention before the loop runs. The lesson is in the chain the game shows afterwards, not in any stated advice. No health, calm or wellbeing claim is made or implied.

## Three adjectives

- **Legible**: every upset has a visible cause in the end list.
- **Unhurried**: the loop is fixed, paced by the player, and never times out a choice.
- **Plain**: one intention, one villager, one moment. No hidden stats.

## Palette (hex, with contrast intent)

| Token | Hex | Use | Intent |
| --- | --- | --- | --- |
| Paper | `#F4EFE6` | screen background | base surface |
| Ground | `#E8DDCB` | square ground | low-contrast field |
| Line | `#B9AA94` | grid lines | decorative only |
| Ink | `#1F2A30` | all text and rings | about 12:1 on Paper |
| Well | `#3B4F56` | well walls | dark, distinct from people |
| Calm | `#2A6F61` | calm circles, Paper initials | about 5:1 with Paper text |
| Irritated | `#8A5A08` | irritated squares, Paper initials | about 5:1 with Paper text |
| Upset | `#A8402A` | upset triangles, Paper initials | about 5:1 with Paper text |

Colour only reinforces mood; the shape (circle, square, triangle) and the on-screen word in the status line carry the meaning.

## Type sizes

- Title: 32 px.
- All other UI, instruction, status and chain text: 22 px minimum.
- Board initials: 22 px.
- Every button: 48 px tall minimum, full width of its cell.

## Signature interaction

One intention, placed before Play, at a chosen second of the loop. The intention is a window of 16 ticks (8 seconds), not a permanent change. Afterwards the square runs by itself, and the end screen traces the cause of every mood change.

## Scenes and difficulty targets

Scene 1 (Rain at the Well) has two trouble threads that feed each other: a north-lane bump between Tobin and Mara that spreads to Ilse and Doru, and a second jam where Hesk is stuck behind Ilse and her snaps reach Wren and Pell. Different single intentions help different parts: patience on Mara ends the whole chain, while help or hold-the-door on Ilse or Wren only eases one part.

Every scene must have a meltdown with no intention, at least one full solution, full solutions under 10% of legal placements, and at least six partial placements across three villagers. The measured counts are in README.md.

## Accessibility notes

- Shapes plus words for mood; no colour-only signals.
- Touch targets at least 48 px; scrolling layout with 16 px side margins; no horizontal scroll.
- No timers that punish slow play: Pace lets the player choose one tick a second or two ticks a second, and Step advances one tick at a time.
- Restart and Pause are always available; the loop never ends early.
- Not yet tested with adults 40+. Font size and contrast are targets, not validated results.
