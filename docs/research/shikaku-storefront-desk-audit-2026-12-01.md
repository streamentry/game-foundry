# Shikaku storefront desk audit — U.S., 2026-12-01

**Verdict: provisional `wedge` on player need, unproven on acquisition.** Kakuro failed the player-need test ([desk audit](kakuro-storefront-desk-audit-2026-12-01.md)); Shikaku passes it. The most-rated Shikaku app draws dozens of recent complaints about mid-puzzle ads, and the newer leader draws complaints about repeated and illogical levels. Better, ad-free Shikaku apps already exist, but they are small. So the gap is about being found, not about the product, and about 24 new apps have rushed in since LinkedIn launched its Shikaku game in March 2026. Shikaku becomes the first-game candidate only if the device rank check (step 1 below) shows small apps can reach the top 10.

**What this is and is not.** This is the desk half of the [storefront audit](storefront-audit.md), using the same method as the Kakuro audit: Apple's public Search API (catalog order, **not** App Store rank), listing claims, and Apple's public U.S. review feed (paraphrased, without names). Raw JSON is in the git-ignored `docs/research/raw/shikaku-desk-audit-US-2026-12-01/`. Nothing here measures search volume, installs or fit for adults 40+. Reviews say nothing about reviewers' ages.

## 1. Who is there

Apple Search API, US, term `shikaku`, first 10 results (catalog order, not rank):

| # | App | Publisher | Ratings (avg) | Last update | Released |
| ---: | --- | --- | ---: | --- | --- |
| 1 | Shikaku - Brain Workout | Voodoo | 1,117 (4.72) | 2026-07-21 | **2026-05** |
| 2 | Fill Shikaku | Voodoo | 3,227 (4.45) | **2025-01-24** | 2022 |
| 3 | Shikaku: Rectangles | Bridge Digital Europe (De Groot Studio) | 16 (4.38) | 2026-03-15 | 2026-02 |
| 4 | Rectangles - Shikaku Puzzle | MoreThanThat | 85 (4.85) | 2026-11-13 | 2025-11 |
| 5 | Shikaku: Grid Logic Puzzle | Rohan Gajjar | 2 | 2026-10-24 | 2026-05 |
| 6 | Shikaku [Rectangles] | Hilal Ahmad | 11 | 2026-11-26 | 2026-10 |
| 7 | Shikaku Land — Number Logic | Kirill Korniushchenkov | 2 | 2026-10-07 | 2026-06 |
| 8 | Shikaku: CellBlock puzzle | Huy Huynh | 0 | 2026-11-15 | 2026-03 |
| 9 | Tatami ∞ | Kaylee Calderolla | 80 (4.86) | 2026-11-12 | 2025-04 |
| 10 | Shikaku: Logic Number Puzzle | Jesus Olivas | 1 | 2026-10-24 | 2026-07 |

All are free to download. Observations:

- **Voodoo holds 95.7%** of the ratings in these ten (4,344 of 4,541). Its new app collected 1,117 ratings in about six months. Voodoo is a large publisher that buys installs, so those ratings show the game can find players, not that organic search delivers them.
- **LinkedIn's daily game changed the field.** LinkedIn launched *Patches*, a Shikaku variant, on 2026-03-18 ([LinkedIn announcement](https://news.linkedin.com/2026/LinkedIn-Announces-Patches-A-New-Thinking-Oriented-Game-Inspired-by-Zip/LinkedIn-Announces-Patches-A-New-Thinking-Oriented-Game-Inspired-by-Zip), [coverage](https://www.pocketgamer.biz/linkedin-launches-new-logic-puzzle-game-patches)). Of 32 Shikaku-type apps across four queries, **24 were released after that date**. Several use the Patches name, which belongs to LinkedIn. We must not.
- **A few newcomers got some traction:** *Shikaku Go* (Superfun Games, 233 ratings since July 2026), MoreThanThat's *Rectangles* (85), *Tatami ∞* (80), Gadhiya's *Patches* (34), Innerblooming's *Rectangles* (32). Most others have 0–6 ratings.
- **Search terms:** `shikaku puzzle` and `rectangles puzzle` mostly return the same apps, with block puzzles mixed in under `rectangles puzzle`. `divide by squares` returns maths drills, so drop it.
- **Activity is larger than Kakuro's.** The six apps sampled drew **119 written U.S. reviews in 24 months**, 61 of them for Fill Shikaku alone. The four Kakuro leaders drew 57 in total.

## 2. What the leaders offer (listing claims and reviews)

| App | Help / logic | Content | Ads / price | Other |
| --- | --- | --- | --- | --- |
| Fill Shikaku (Voodoo) | None claimed | Levels; repeats after ~100 (review) | Ads after each level **and mid-puzzle**; paid ad removal reported as not working; rated 17+ | Drag to draw |
| Shikaku - Brain Workout (Voodoo) | Auto-checks each rectangle; LinkedIn-style unknown-size groups | "Hundreds" of levels; repeats after ~250 (reviews) | Ads (fewer complaints) | 12+ |
| Rectangles (MoreThanThat) | Hints; **one solution reachable by logic** | Daily challenge, six difficulty levels | Some ads (one review asks to pay them off; another says none) | Offline, dark mode |
| Tatami ∞ | No hints claimed; some boards have more than one solution (review) | 200 free, endless generated boards plus 100 handcrafted | **No ads, no tracking**; one $4.99 unlock | Sync, dark mode; a Shikaku-like variant |
| Shikaku: Rectangles (Bridge) | Optional assists | Daily chapters, endless generator | **No ads** | |

Our [Shikaku Garden](../../games/shikaku-garden/README.md) has 60 unique-solution boards (4×4–7×7), two taps to draw a rectangle (corner, then opposite corner), undo, no timer and no ads. It has **no hints, no daily puzzle and no generator.** Reviews show heavy players get through hundreds of levels within days (one reached level 600 in three days), so 60 boards would not hold them.

## 3. Review sample (20 dated U.S. reviews, mixed sentiment)

| App | Date | ★ | Theme | Paraphrase |
| --- | --- | ---: | --- | --- |
| Fill Shikaku | 2025-06-19 | 2 | mid-puzzle ads | Likes the puzzle style, but ads pop up mid-puzzle as if on a timer |
| Fill Shikaku | 2025-08-20 | 2 | paid, still ads | Bought ad removal and still sees ads; support didn't help |
| Fill Shikaku | 2025-11-08 | 2 | ads, price | Ads after every level and sometimes mid-level, plus audio ads; expect to pay about $6 |
| Fill Shikaku | 2025-11-25 | 3 | repeats | Addictive, past level 600 in three days, but puzzles repeat every ~100 levels |
| Fill Shikaku | 2025-12-29 | 2 | correctness | Level 10 can't be solved under standard rules |
| Fill Shikaku | 2026-02-15 | 1 | paid, still ads | Even after paying, has to watch three ads to earn a key for a level |
| Fill Shikaku | 2026-02-23 | 2 | ads, alternatives | The game is fine but ads are unbearable; better alternatives exist |
| Fill Shikaku | 2026-06-11 | 1 | mid-puzzle ads | Counted 13 ads during one level |
| Fill Shikaku | 2026-05-29 | 5 | praise | Easy to grasp yet makes you think flexibly |
| Brain Workout | 2026-07-02 | 1 | logic | Auto-validation means trying each block until accepted instead of reasoning |
| Brain Workout | 2026-07-14 | 3 | depth, repeats | After 250 levels difficulty hasn't changed and levels repeat |
| Brain Workout | 2026-09-11 | 4 | logic | Large unknown-size areas leave no logical way to finish |
| Brain Workout | 2026-07-18 | 5 | praise | Fun, barely any ads |
| Rectangles (MTT) | 2026-03-16 | 5 | ease | Easiest, most relaxing Shikaku app they have used; great variety |
| Rectangles (MTT) | 2026-04-21 | 5 | learning | Had never played Shikaku; the app made it easy to learn |
| Rectangles (MTT) | 2026-05-31 | 3 | controls | On Extreme, selecting cells by gesture often takes many tries |
| Tatami ∞ | 2025-09-29 | 5 | fair price | 200 free levels, no ads or tracking, one $4.99 unlock |
| Tatami ∞ | 2026-02-20 | 4 | correctness | Great design, but many boards have more than one solution |
| Tatami ∞ | 2026-03-13 | 3 | content | Finished the 200 free levels too fast |
| Patches (Gadhiya) | 2026-04-04 | 2 | ads | After an update, levels need an ad to get more time |

**Theme count across all 119 recent reviews (read manually):**

| Theme | Count | Where |
| --- | ---: | --- |
| Ads (mid-puzzle, unskippable, stuck ad screens, too frequent) | 56 of Fill Shikaku's 61 | Plus 1 Brain Workout, 1 Patches |
| Paid to remove ads, still got ads | 7 | Fill Shikaku |
| Levels repeat or stay too easy | 5 | Brain Workout 4, Fill Shikaku 1 |
| Unsolvable or non-logical boards | 5 | Brain Workout 3, Fill Shikaku 1, Tatami 1 |
| Input / gesture trouble | 2 | Fill Shikaku, Rectangles (MTT) |
| Content runs out | 1 | Tatami |
| 4–5★ reviews of the two small apps (mostly praising clean design, no ads, fair price) | 38 | Tatami 26 of 27, Rectangles (MTT) 12 of 15 |

## 4. Stop-rule check (same rule as Kakuro)

| Condition | Finding |
| --- | --- |
| Incumbents explain deductions | **Not the leaders.** Voodoo's apps offer no teaching, and Brain Workout's auto-check is criticized for removing logic. MoreThanThat claims hints and logic-only puzzles. |
| Large type | No app claims it. Untested. |
| Offline at a fair price | **Yes, in small apps:** Tatami ($4.99 one-time, no ads), Bridge (no ads), MoreThanThat (offline). |
| Repeated unmet need | **Yes, at scale, in the leaders.** 56 ad complaints and 7 "paid, still ads" in Fill Shikaku; repeats and illogical boards in Brain Workout. |

**Result: unlike Kakuro, the stop rule is not met.** The need is repeated, recent and centered on the apps most players actually find. It is met only by apps with ≤ 85 ratings each. A clean, logical, fair-price Shikaku is a real player benefit. The open question is acquisition: why haven't ad-free Shikaku apps grown, and could we do better from organic search alone?

**Strongest counterargument:** the gap is visible to everyone. About 24 entrants launched in eight months, and the good ones (MoreThanThat, Tatami, Bridge) still have ≤ 85 ratings. If careful, ad-free apps can't climb against Voodoo's paid installs, ours probably can't either. Also, interest driven by LinkedIn may fade, and some of it is branded ("Patches"), which we can't target.

## 5. Next steps, cheapest first

1. **Device rank capture (decides acquisition).** On a physical iPhone in the U.S. storefront, record the top 10 unsponsored results for `shikaku` and `shikaku puzzle` using [storefront-audit.md](storefront-audit.md). **Continue** if at least two small ad-free apps (under 100 ratings) appear in the top 10, which would show the search can be entered. **Stop** if Voodoo and other paid-acquisition apps fill the top five and small apps sit below 10.
2. **Five-player head-to-head against the strongest ad-free app**, not against Voodoo. Five U.S. adults 50–75 play beginner boards in MoreThanThat's *Rectangles* and in Shikaku Garden, in counterbalanced order. Record drawing errors (two taps versus dragging), help requests and preference. Same gate as Kakuro: at least 3 of 5 hit a specific problem in the competitor and at least 4 of 5 complete and prefer ours.
3. **Only if 1 and 2 pass:** add the missing basics to Shikaku Garden: a unique-solution generator with difficulty grading (60 boards would not hold heavy players), a daily puzzle and logic hints. Avoid LinkedIn's Patches name and its badge rules; classic Shikaku needs neither.
4. **Kakuro stays paused** ([audit](kakuro-storefront-desk-audit-2026-12-01.md)). Until step 1 is done, no first-game candidate is confirmed.
