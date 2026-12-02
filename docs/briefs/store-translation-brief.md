# Store listing translation brief — evergreen ten (agents)

Repo: `/Volumes/SANDISK-Data/game-foundry`. No git commands, no sub-agents.
You get a list of **languages** and a list of **game slugs**. For each pair, write
`games/<slug>/docs/store/i18n/<lang>.json`. Never touch `en.json`, `en-US.json` or other files.

**Source:** `games/<slug>/docs/store/i18n/en.json` with keys `subtitle`, `keywords`, `short_description`,
`description`, `promotional_text`, `release_notes`. Language keys and the store locales they map to are in
`store/metadata/store-locales.json`. Use exactly those keys (`zh-Hans`, `pt-BR`, `es-419`, …).

Write **one Python script per language** in your scratch directory that holds the translations in a dict and
writes every file with `json.dump(obj, f, ensure_ascii=False, indent=1)`:

```json
{"lang": "<key>", "status": "machine translation — native review pending",
 "subtitle": "…", "keywords": "…", "short_description": "…", "description": "…",
 "promotional_text": "…", "release_notes": "…"}
```

## Rules
- Write fluent, natural store copy for adult players, in a calm and warm tone, keeping the same meaning. Add no claims: no "best", "#1", prices, health or brain-training claims, or "free" unless the source says it.
- **Product names stay in English Latin script** (Daily Fill-In, Farkle Table, Daily Logic Mystery, Cribbage Table, Bridge Isles, Codeword Press, Hanafuda Garden, Acrostic Notes, Kakuro Compass, Pinochle Parlor). Generic game names may use the usual local term (Kakuro, Hashi, Cribbage, Pinochle, Farkle, Koi-Koi, crossword, codeword).
- **Word games** (daily-fill-in, codeword-press, acrostic-notes): the puzzles are in English. Say naturally that the puzzles are in English (for example "English-language word puzzles").
- Limits: `subtitle` ≤ 30 characters; `short_description` ≤ 80; `promotional_text` ≤ 170; `description` ≤ 4000; `keywords` comma-separated with no space after commas, **≤ 100 UTF-8 bytes** (non-Latin scripts use 2–3 bytes per character, so use fewer terms), and no words from the product name.
- Translate every sentence of the source faithfully, including reassurance lines such as "There are no stakes, no money and no wagers"; never add gambling or money claims of your own.
- Keep paragraph breaks (`\n`) and bullet lines (`• `). Don't translate URLs. Keep numbers as numbers.
- Right-to-left languages (ar, he, fa, ur): write naturally RTL, with product names left in Latin.

## Finish
Run `python3 tools/store_catalog/check_i18n.py <your langs>` and fix until it prints `0 problems`.
Report only the checker's final line plus the file count you wrote.
