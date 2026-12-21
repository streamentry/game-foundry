# DESIGN.md: The Difficult Guest

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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

## Motion and endings (run 20261201-0403)

- After each reply the track pointer glides to the new openness (cubic ease-out, 0.25 s, `scripts/feel.gd`) and ends exactly on the cell. Reduce motion snaps it. The glide never gates input.
- When a visit ends, the board shows a still picture by shape: opened up = a second cup opposite the first, both steaming; walked out = an empty stool; left = the guest smaller, at the edge, seen from behind. No flashes and no colour-only cue (`StallBoard.scene_for`, `tests/test_feel.gd`).
- At night end the board shows one cup per visit in visit order: full and steaming (opened up), upturned (walked out), empty outline (left). The line and the board's accessible name add a plain tally sentence ("Tonight four guests opened up, one walked out and one left."). It describes; it never scores (`Rules.tally_sentence`, `tests/test_rules.gd`).
- A small "You said: ..." line above the guest's words repeats the player's last reply in the visit. It clears with the next guest and survives a reload (`last_reply` in the run save; older saves without it still load).

## Hints

Hints appear only after early exits in a row (a visit that ends without the guest opening up). Three: a question about the last exchange. Four: point at the track ("Watch the marker above the guest after each reply. Which way did it move?"). Five or more: the plain rule. None of them is in How to play (`tests/test_rules.gd` checks the hidden-rule word list).

## Night plan

| Night | Name | Introduces | Rest beat | Evidence |
| --- | --- | --- | --- | --- |
| 1 | The easy hour | The loop: four replies, Pour tea, endings. A friend, three strangers and two regulars; 4 to 6 beats needed. | Pour tea (no turn) | `tests/test_guests.gd`, `tests/test_plan.gd` |
| 2 | Strangers | Strangers who need longer (5 to 7 beats); the first returning regular (Corin), whose opener depends on how night 1 ended. | Pour tea | `tests/test_plan.gd` (returning guest, new faces) |
| 3 | The regulars | Two returning regulars (Harlan, Bea) remember their last visit; three new regulars and the longest visits (6 to 7 beats). | Pour tea | `tests/test_plan.gd` (two returning, openers exist) |

The mean beats needed never falls from one night to the next, every guest needs 4 to 7, and no guest line, reply or ledger line repeats word for word anywhere in the roster (`tests/test_plan.gd`).

## Events (design only; nothing is recorded or sent)

The game has no game-specific event-funnel analytics and no gameplay network code. These names exist so playtest notes and any future, consented measurement talk about the same moments:

| Event | When | Fields a playtest note would record |
| --- | --- | --- |
| first_launch | First start, intro shown | none |
| visit_start | A guest's first line appears | night, guest |
| reply | A reply is tapped | night, guest, beat (never the reply kind on screen) |
| tea | Pour tea is pressed | night, guest |
| visit_end | Opened up, walked out or left | night, guest, outcome, beats |
| hint_shown | A hint line first appears | tier (question, track, plain) |
| night_end | Last visit of a night ends | night, tally |

## Accessibility notes

- Every button has text or an accessible name; the board has an accessible name that updates.
- No timers. Typing speed is set in the Menu; tapping the line finishes it.
- Reduce motion turns off the lantern glow and the pointer glide, and makes lines appear whole. Outcomes are identical with it on or off (`tests/test_scene.gd`).
- Gestures never scroll the page (`tests/test_scene.gd`, touch section); the board consumes them.
- Text is plain adult English. Not validated with adults 40+ or with screen readers.
- The game makes no claims about mood, stress, cognition, mental health or emotional regulation.
