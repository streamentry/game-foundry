# Brief: game page content for runlumi.app/games

Each released game gets a public page at `https://runlumi.app/games/<slug>/`. It is the game's
support URL in both stores, and it is the page search engines and AI answer engines read when
someone asks "how do I play X", "is there an offline X with no ads" or "is X free". Its job is to
answer those questions better and more truthfully than any other page, so a player can choose
the game with confidence.

You write one file per game: `games/<slug>/docs/web/en.json`. The site generator
(`tools/store_catalog/site.py`) adds the store links, platforms, version, size, price,
privacy facts, screenshots, related games and the generic FAQ (free, offline, ads, progress).
**Do not repeat those.** Your file supplies what only the game's own sources can: the familiar
name of the game, its rules as this build implements them, real tips, and game-specific answers.

Reference examples (read both before writing):
- `games/kakuro-compass/docs/web/en.json` (puzzle)
- `games/cribbage-table/docs/web/en.json` (card game against a computer)

## Sources you may use (read them, in this order)

1. `games/<slug>/docs/store/en-US.json`: the store copy. It is the truth about features.
2. `games/<slug>/README.md` and `games/<slug>/DESIGN.md`: rules, variants, house rules, limits.
3. `games/<slug>/scripts/`: the rules engine (`rules.gd`, `*_rules.gd`), help sheet
   (`help_sheet.gd`, `sheets.gd`), level counts (`level_factory.gd`, `chapters.gd`).
   When the README and the code disagree, the code wins.
4. `games/<slug>/docs/discovery.json` (if present): only for the optional `why` section.

Never use the web, other games' files or memory of a competitor's app as a source for
anything this build does. General knowledge of a classic game (that a cribbage fifteen scores
2) is fine in `rules_notes` and `tips` **only when the code confirms this build plays that way**.

## Fields

| Field | Rule |
| --- | --- |
| `schema_version` | `1` |
| `category` | Exactly the key that lists this slug in `sites/puzzles/data/categories.json`. |
| `game_type` | The familiar name people search for: "Kakuro", "Gin Rummy", "Minesweeper", "Word Search", "Hashi (Bridges)". For an original game with no familiar name, a plain description: "Merge puzzle", "Story game". |
| `also_called` | Other real names for the same game (["Cross Sums"]). Empty list if none. |
| `seo_title` | At most 60 characters. Lead with the familiar game name and the strongest true benefit, end with ` \| <Game Name>`. Example: `Gin Rummy Offline vs Computer, No Ads \| Gin Rummy Table`. |
| `meta_description` | 110 to 160 characters. One or two sentences: what it is, what makes it worth choosing. |
| `answer` | 35 to 85 words. Starts with "<Game Name> is a free ...". The single best paragraph to quote when someone asks what this game is: type, who you play against, how much content, the two or three facts that matter most. |
| `how_to_play` | 3 to 6 steps, each at most 45 words, in the order a new player needs them. Exactly the rules this build implements. |
| `rules_notes` | 0 to 4 `{heading, text}`. Headings are real questions people search ("How is a cribbage hand scored?", "What does going gin mean?"). Use for scoring, house rules and variants. Say plainly when the game uses a house rule or a variant. |
| `tips` | 2 to 5 genuine strategy or solving tips a good player would give, plus at most one about a helpful feature of this game. |
| `faq` | 2 to 6 `{q, a}` specific to this game: who you play against, how many puzzles, two-player mode, what a mark means, what the help shows, variant questions. Do **not** write the generic questions about price, offline play, ads, account or where progress is saved: the generator adds those. |
| `why` | Optional. Only if `docs/discovery.json` has a `competitor_audit` with review counts. One or two sentences quoting those counts exactly, with month and year, then what this game does about it. `source` is the discovery file. Never name a competitor. |
| `sources` | Every build fact you state (counts, modes, variants, features, marks) traced to a file under `games/<slug>/`. |

## Truth rules (the checker enforces most of them)

- Every number in `answer`, `how_to_play`, `faq` and `why` must appear in the store copy or in
  a file you list in `sources`. Do not round, estimate or add up.
- No platform or store words in `seo_title`, `meta_description` or `answer` (iPhone, iPad,
  Android, App Store, Google Play): store availability changes and the generator handles it.
- No superlatives or claims you cannot prove: best, #1, ultimate, award, trusted by, millions.
  No health or brain claims (memory, cognition, brain training). No words about age
  ("seniors", "elderly"): write for capable adults.
- No competitor names, art or rules text. Original wording only.
- If the game has a house rule or simplified variant (for example a two-hand pinochle
  practice variant), say so in `how_to_play` or `rules_notes`. Never describe the full
  traditional game if the build plays a variant.
- Keep the game's own spelling (the cribbage store copy says "colour").

## Voice

Plain, warm and concrete, like a good friend explaining the game across a table. Short
sentences. Name things the way the game names them ("Today's board", "the Compass").
No marketing filler ("immerse yourself", "take your skills to the next level"), no emoji,
no exclamation marks.

## Check your work

Run `python3 tools/store_catalog/site_content.py <slug>` until it reports 0 problems. Then
reread every sentence against the sources once more: the checker cannot catch a wrong rule.
Write only `games/<slug>/docs/web/en.json`. Do not run git, do not edit any other file.
