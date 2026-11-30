# DESIGN.md: The Difficult Guest

## Positioning

A small tea-stall conversation game for adults aged 40 and older (primary audience per AGENTS.md; age fit not validated). The player is a tea seller, not a therapist: guests bring complaints, and the player chooses one of two replies at each beat. The game shows what happened after each choice and makes no claim that it helps the guest, the player, or anyone's mood, memory or health.

## Three adjectives

- **Unhurried**: the stall is quiet, typing pace is adjustable, nothing forces a reply, and tapping the line finishes it.
- **Honest**: both kinds of reply are on screen at the same size and style, so the cost of a sharp line is felt, not hidden.
- **Specific**: each guest has an original name, a role and a worry; no stock characters.

## Palette

| Token | Hex | Use |
| --- | --- | --- |
| Paper | `#F6F0E4` | Page background. |
| Ink | `#22203A` | All text and outlines. |
| Card | `#FFFCF5` | Reply and action buttons; overlays. Hover `#EFE6D3`, pressed `#E3D6BD`. |
| Muted ink | `#5B5770` on disabled `#E9E2D4` | Disabled buttons. |
| Hint fill | `#F3DDBF` | The hint line only. |
| Focus | `#A4561A` | Focus ring (3 px outside the 2 px ink edge). |
| Counter | `#C9B79B` | Shape only; never carries text. |
| Empty cell | `#D8CCB6` | Unfilled openness cell. |
| Open cell | `#2E6F6A` | Filled openness cell. |
| Storm cell | `#A4561A` | Far-left cell for a walk-out. |
| Guest | `#4B4870` | Silhouette; mouth shape carries mood. |

Every text pair is listed in `scripts/palette.gd` (`TEXT_PAIRS`) and must reach 4.5:1 (`tests/test_contrast.gd`).

## Replies: no visual ranking

Listen and Witty replies look the same: same card, same border, same size, and no type label. The kind is not shown anywhere, not even in the accessible name. The four replies appear in a per-beat order seeded by guest and beat, the same on every visit and after reload, so position does not reveal the kind. A witty line may read as tempting through its words only.

## Type sizes

- Title 26 px; conversation text 22 px; menu and first-run text 20 px; reply text and small labels 18 px. At 125% and 150% text, every size scales together.
- Reply buttons grow with their text (wrapped height, minimum 56 px). Action buttons are at least 52 px tall.
- Board: 80 px at 100% text, scaled with text size.
- Landscape: the board and conversation sit left, the replies right. Portrait: header, board, conversation, replies.

## Signature interaction

A guest's openness moves on each beat: listening replies raise it by one, witty replies lower it by one or two. Pour tea spends no beat and softens the next witty reply. The openness track shows a diamond where the guest opens up and a dark cell at the far left where they walk out. Those shapes, not colour alone, carry the state.

## Accessibility notes

- Every button has text or an accessible name; the board has an accessible name that updates.
- No timers. Typing speed is set in the Menu; tapping the line finishes it.
- Reduce motion turns off the lantern glow and makes lines appear whole. Outcomes are identical with it on or off (`tests/test_scene.gd`).
- Gestures never scroll the page (`tests/test_scene.gd`, touch section); the board consumes them.
- Text is plain adult English. Not validated with adults 40+ or with screen readers.
- The game makes no claims about mood, stress, cognition, mental health or emotional regulation.
