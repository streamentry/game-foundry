# DESIGN.md: The Difficult Guest

## Positioning

A small tea-stall conversation game for adults aged 40 and older (primary audience per AGENTS.md; age fit not validated). The player is a tea seller, not a therapist: guests bring complaints, and the player chooses one of two replies at each beat. The game shows what happened after each choice and makes no claim that it helps the guest, the player, or anyone's mood, memory or health.

## Three adjectives

- **Unhurried**: the stall is quiet, typing pace is adjustable, nothing forces a reply, and tapping the line finishes it.
- **Honest**: both kinds of reply are on screen at the same size and style, so the cost of a sharp line is felt, not hidden.
- **Specific**: each guest has an original name, a role and a worry; no stock characters.

## Design system

- **Typeface:** Source Serif 4 (variable font, `fonts/SourceSerif4-Variable.ttf`), SIL Open Font License 1.1 (`fonts/OFL.txt`). Body text is regular weight; titles and buttons are bold (wght 700), set in `scripts/theme_builder.gd`.
- **Palette:** soft rose paper with plum ink and a terracotta focus accent. Tokens live in `scripts/palette.gd`.

| Token | Hex | Use |
| --- | --- | --- |
| Paper | `#F5E8E6` | Page background (soft rose). |
| Ink | `#2A1F3A` | All text and outlines (plum). |
| Card | `#FDF7F6` | Reply and action buttons; panels. Hover `#F3E2DF`, pressed `#E9D2CE`. |
| Muted ink | `#5E4E6E` on disabled `#E6D9D8` | Disabled buttons. |
| Hint fill | `#F1D9D2` | The hint line only. |
| Focus | `#A4561A` | Focus ring (3 px), the signature terracotta accent. |
| Shadow | plum `#2A1F3A` at 18% | Soft drop shadow under cards and panels. |
| Track | `#E5CDC9` | Scrollbar track. |
| Counter | `#CDB4B1` | Shape only; never carries text. |
| Empty cell | `#DCC3C0` | Unfilled openness cell. |
| Open cell | `#5B4278` | Filled openness cell (plum). |
| Storm cell | `#A4561A` | Far-left cell for a walk-out. |
| Guest | `#6A5680` | Silhouette; mouth shape carries mood. |

- **Shape language (PLACE-CARD):** cards and panels have an 8 px corner radius, a 1 px ink border, and a soft drop shadow (size 6, offset 0/3, plum at 18%). The focus ring is 3 px terracotta with no fill change. Touch targets stay at least 48 px.
- **Icon:** `tools/make_icon.py` draws `icon.png` (1024 px), `icon_bg.png` and `icon_fg.png` on a deep plum field. The motif is a cream teacup on a saucer with two terracotta steam wisps. In the game, the cup is the reply-and-tea ritual, and the steam is the warm, slow pace of the stall. It has no text and no figures.
- **Visual difference:** the only rose-and-plum game in the set: a place-card stall with a serif voice and a teacup mark.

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
