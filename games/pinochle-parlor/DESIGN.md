# Pinochle Parlor — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the club-room satisfaction of laying down a fine meld — *"double pinochle!"* — then winning the tricks that matter.

## Why this game exists
Pinochle players skew older and loyal, but mobile versions are cramped, partner/auction-heavy, and assume full rules knowledge. Ours is a **two-player practice parlor: melds explained and highlighted, legal cards marked, trick values shown, a patient opponent**. Documented practice variant (README) — not full auction partnership pinochle.

## Fantasy & context
An art-deco card room: midnight navy walls, brass lamps, a green baize table, cream cards. Sessions 8–12 minutes per deal.

## First 30 seconds
1. Opens on a dealt 12-card hand with melds auto-detected and listed ("Pinochle (J♦ + Q♠) · 4"). Coach: *"Your melds score once — they're highlighted for you."*
2. Coach: *"Lead any card. While cards remain in the stock, you don't have to follow suit."*
3. Coach: *"Legal cards stay bright. Aces and tens win the most points."*

## Core loop & pacing
Meld review (one tap "Score melds") → trick play (you lead/follow; computer plays after 0.6 s) → winner draws first from stock → stock exhausted: strict follow rules with legal-card highlighting → last trick +10 → deal summary (meld + trick points) → next deal.

## Retention (ethical)
Completed deals and wins vs the Host, plus parlor records (best opening meld, best deal total) shown on the deal summary with a calm "New best meld." line. No streaks, no goals; records never gate anything.

## Key events (E2, local only)

Defined for design review; no game-specific event funnel is sent; gameplay needs no network connection:

| Event | When |
|---|---|
| first_launch | no save file on start |
| deal_start | a new deal is dealt |
| melds_scored | player scores opening melds |
| suggest_used | player taps Suggest |
| trick_played | player's card resolves a trick |
| deal_finished | 24th trick; records updated |
| setting_changed | any Menu toggle |

## Visual system (dark theme)
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `NAVY` | `#18203A` | full-bleed wall + subtle deco line pattern (thin brass lines at 8% alpha) | |
| `BAIZE` | `#1F5A47` | table surface (rounded, inset shadow) | |
| `CREAM` | `#FFFBF1` | cards, panels | |
| `INK` | `#1A1A24` | text on cream | 17:1 |
| `BRASS` | `#D3AE63` | primary keys, trump marker frame, legal highlight ring | INK on BRASS 9:1 |
| `IVORY_TEXT` | `#F1E9D6` | text on navy/baize | 13.9:1 / 7.6:1 |
| `CARD_RED` | `#B3261E` | hearts/diamonds | 6.2:1 on CREAM |

**Type:** Lora (`games/note-and-dissolve/fonts/Lora-Variable.ttf`) 600–700 for title, scores, meld names (deco-ish elegance); Figtree (`games/slowstep/fonts/Figtree-Variable.ttf`) UI.

**Layout:** title + Menu; scoreboard plaques (You / Parlor Host) with meld + trick split; **trump marker** — the turned card in a brass frame labeled "Trump: ♥ Hearts"; stock count "Stock 14"; **baize table** — trick area with led card and reply; **your hand** of 12 `card_face` cards in two overlapping rows if needed (≥ 56×80 each, tap targets still ≥48 wide via overlap 40%); legal cards bright + brass ring, illegal dimmed with "can't play: must follow hearts" on tap; action key; narration.

**Meld chips** name their cards ("Pinochle (J♦ Q♠) · 40", "Royal marriage (K Q ♥) · 40", "Aces around · 100"). Pinochle is J♦ + Q♠, the pair the hand highlights (fixed 2026-12-05; the scorer previously paid J♥ + Q♠). **Suggest** (secondary key under the action key, hidden before melds are scored and after the deal) offers one legal card and a reason, sweeps that card brass, and changes nothing else. **Still out** line on the baize, shown only once the stock is empty: unseen aces, tens and trumps, counted from the player's hand, played cards, the card led and the turned trump.

**Cards:** `card_face.gd`, `four_color` setting available.

**Iconography:** art-deco fan (three brass lines), cards. App icon: J♦ + Q♠ fanned on navy with a brass deco sunburst.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Meld detected | meld cards `sweep` brass in sequence, meld chips `pop` | chime |
| Play card | card glides to table | place |
| Trick won | both cards slide to winner's side, points chip "+21" floats up (skipped with Reduce motion) | tap |
| Suggest | suggested card `sweep` brass (skipped with Reduce motion) | none |
| Illegal tap | card `shake`, reason line | error |
| Deal won | `celebrate` brass/cream/baize, summary **Next deal** | solve |

## Audio
Marimba (generated), low and warm.

## Accessibility
Text suits + shapes; legal state in names ("Ace of hearts, playable"); 16 px floor; meld explanations in words.

## Copy voice
Courteous host. "You must follow hearts now that the stock is empty."

## QA modes
`mid`, `melds`, `win`, `menu`.

## Not doing
Auction, partners, online play, ads, timers, wagering.

## Open validation
Experienced pinochle players must review the practice variant before release; learnability with newcomers 40+ untested.
