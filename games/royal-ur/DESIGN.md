# Royal Game of Ur: Open Dice - design

Build contract: [docs/CONTRACT.md](docs/CONTRACT.md). This file records how the game looks, moves and speaks.

## Audience and accessibility needs

Adults 40+ who like old board games and history, or met the Game of Ur in a museum or a video. **Age fit is not validated** and nobody in that group has played this build. Assumed needs, to be tested with players:

- Read at arm's length: body text 18 px or more, nothing under 16 px, a large numeral for the throw.
- No precise or fast gestures: every control at least 44 px, a move takes two taps, no timers.
- Never colour alone: the two sides differ in tone, dot colour and a ring; every state has a shape.
- Options that stay: Larger text, High contrast, Reduce motion, sound and vibration switches, hit chance on or off.

## Thesis

The one thing players of rival apps say they do not trust is the dice. So the dice are on the table: throw your own four coins, or check every app throw afterwards from one number whose code was on screen before the first move. The unconventional choice is that the app invites you to take its dice away from it.

The signature interaction is "look before you step": the first tap lifts a piece, draws the way it would go as small gold dots, shows a faint copy where it would land and, as sixteen dots, how many of the next throws could hit it there (no number on a rosette, where the mover throws again first). The second tap moves.

## Visual reference

The shell, lapis and carnelian inlay of the boards excavated at Ur, and their H-shaped track of twenty squares. The motifs (four eyes, dot border with a diamond, woven cross, four darts) and the eight-petal rosette are drawn for this game in code (`scripts/art.gd`); no museum photograph, no other game's art, no bitmap.

## Layout

Portrait, one centred column at most 520 wide.

| Part | Contents |
| --- | --- |
| Header | Home (left), "Royal Game of Ur" with the dice code under it, round "?" (right) |
| Board | three columns by eight rows; middle column is the shared squares 5 to 12; own squares 1-4 below and 13-14 above on each side; the two empty rows of each side column hold that side's waiting and finished pieces |
| Tray | one status line with Hint beside it while a piece is to be chosen, the hit chance once one is, the thrower's disc, four dice, the total, one button |

The one button is **Throw** or **Move**; Hint never stands where Throw was. With own coins the dice row becomes five keys, 0 to 4. After a win the button is **See the result** and only opens the summary; a new game starts from the summary or from Home, never from that button. Sheets (Home, Settings, Help, Dice record, About the dice, the end of a game) cover the table with a title, a round close button and one scrolling column; Home keeps "Start game" fixed below it, under a line saying the choices are for the next game.

The board and dice stay left-to-right in Arabic and Hebrew; everything else reads right to left, the hit dots and switches included.

The "?" sheet draws the ivory route on a small board, numbered 1 to 14 with arrows: down your side, up the middle, two squares on your side, off.

Translations differ a lot in length: rows of choices wrap onto more lines, tray buttons are set a little smaller (never under 16 px) before a word would break, and the dice close up to make room.

## Palette tokens (`scripts/palette.gd`)

| Token | Hex | Use | Contrast |
| --- | --- | --- | --- |
| TABLE | #10121C | behind everything | - |
| SHEET | #181B29 | sheets and tray | - |
| PANEL | #222739 | cards, coach card | - |
| LAPIS | #1D3A7A | squares | - |
| LAPIS_BRIGHT | #2A4E9C | chosen switch | SHELL on it 6.6:1 |
| SHELL | #F2EAD7 | text, inlay | 15.6:1 on TABLE, 12.4:1 on PANEL, 9.0:1 on LAPIS |
| SHELL_SOFT | #C8BEA6 | second-rank text | 9.3:1 on SHEET, 8.0:1 on PANEL |
| IVORY / INK | #EFE4C8 / #1C1812 | main key; ivory piece and its dots | 14.0:1 |
| GOLD | #E8C267 | can-move ring, focus, coach frame, recipe lines | 8.7:1 on PANEL, 6.4:1 on LAPIS |
| STONE / STONE_EDGE | #312C2E / #A89A8C | dark piece and its rim | rim on LAPIS 4.0:1; IVORY ring on STONE 10.9:1 |
| CARNELIAN | #B4422A | centres, capture cross | SHELL on it 4.7:1 |
| CARNELIAN_SOFT | #F3A08A | hit dots | 8.3:1 on SHEET |

High contrast also quiets the board: the ornament on the plain squares fades into the lapis, so pieces, rosettes and marks stand out.

`tests/test_contrast.gd` measures every text control on every state (4.5:1, 3:1 from 24 px, 7:1 with High contrast) and these drawn pairs.

## Type

Piazzolla for titles and numerals (lining, even-width figures), Source Sans 3 for everything read; both SIL OFL, licences in `fonts/`. Title 19 on the table and 26 on sheets, status 19, body 18, second-rank 16-17, total 38, coin keys 28. Larger text multiplies each by 1.25.

## Languages

English and 35 translations (no Vietnamese), machine drafts until a native reviewer signs them off. Chinese is drawn with two bundled Noto Sans subsets; Arabic, Hebrew, Hindi, Japanese, Korean and Thai with device fonts, falling back to English where a device has none.

## Icons and marks

Home (drawn house), close (drawn cross), "?" in a ring. On the board: gold ring = can move; lifted disc with a thick ring = chosen; faint disc in a dashed ring = landing place; red cross = that piece goes back; ringed rosette with four studs = safe square; gold dots = the way the chosen piece will go; red frames (broken where it left, whole where it arrived) = the computer's last move; downward chevron = waiting; gold check = finished. The "?" sheet has a key row for each.

## Motion, sound and reduced motion

| Moment | Motion | Length | Sound / haptic | With Reduce motion |
| --- | --- | --- | --- | --- |
| Throw | dice hop and tumble; result already fixed | 0.42 s | place (error for 0) | faces appear |
| Move | the disc hops square by square | 0.11 s a square | place | appears |
| Capture | the hit disc flips over on its way home | 0.34 s | chime | appears in its tray |
| Rosette | eight gold-edged petals open around the disc and close | 1.5 s | chime | petals shown open, still |
| Win | the end sheet, with the winner's disc in an open rosette | - | solve; a page turn when the computer wins | same |

Nothing waits on an animation: the state changes first. The computer pauses about 0.75 s before a throw and 0.95 s before a move so its turn can be followed (longer, 1.25 s, after a throw that could not move). Sounds are the kit's CC0 clips (`assets/sfx/CREDITS.txt`).

## States

First launch (coach step 1, 2, 3; Skip), your throw, choose, chosen (with hit chance, capture or rosette), the computer's turn, own coins, no move, hint, won or lost, end sheet, finished board, resumed game. `main.qa_mode()` names them for captures and tests (`scripts/qa_states.gd`). A damaged save loads as a blank one and a new game starts.

Presses are ignored for 0.25 s after the screen changes, 0.45 s after one's own throw, choice or move (so a slow double tap cannot act twice), and 1 s after a win. There is no take-back: the next app throw is already fixed. Android's back button closes what is open, and on the table saves and leaves.

## Return notes

Twenty English lines in `scripts/nudges.gd`, earned only by a game left in the middle. They nod to the board, not to the player's absence: no score, no streak, no invented people. **Not sent**: this build has no notification bridge, asks for no permission and shows no reminder switch. The lines need a person's review and translation before they could ever be used.

## Anti-patterns

Rule paragraphs on the play screen; coins, gems, ads, energy, streaks or timers; a move on one tap; a claim that the dice are "fair", "certified" or "provably" anything, or that a hint is the "best move"; colour as the only difference; a second take at a throw; anything copied from a rival's board.

## Voice

Plain, short, adult. Say what happened and what to do next ("Computer sent a piece back. Your throw."). No exclamation except "You win!". Numbers as numbers. Never talk down.

## Comparison to make (hypothesis until done)

Against "Royal Game of Ur (AG)" and "Ancient Games" on the same task: taps and words before the first move, whether a player can say why a piece was hit, and whether they can check a throw. None of this has been measured yet.
