# Hanafuda Garden

Independent offline Godot 4.7.2 / GDScript engineering playtest. Original UI, no network, account, ads, payments, gambling, publishing or production approval.

## Play
Koi-koi-inspired two-player Japanese flower-card game, six rounds against a computer. Deal eight cards each and eight to the table. Play a card; capture same-month cards (choose when two match, take all when three match), otherwise leave it. Draw from stock and apply the same capture rule. Check yaku after both actions. When a new/higher scoring combination forms, choose Stop to score or Koi-koi to continue. Computer stops at its first yaku; rounds with exhausted hands and no stop score zero. Most points after six rounds wins. No real-money stakes.

Presentation: each card shows its month number and short month name, its category as a word pill, and a shape mark (never colour alone). Tap a hand card once to preview its matches on the table, again to play it. The first launch opens straight into play with a short coach strip. Stop and Koi-koi are large decision keys with a one-line explanation each. Cards are original procedural month emblems (`scripts/flower_card.gd`), not traditional artwork.

## Run
```bash
godot --headless --path games/hanafuda-garden --editor --import --quit
godot --headless --path games/hanafuda-garden --script res://tests/test_rules.gd
godot --headless --path games/hanafuda-garden --script res://tests/test_scene.gd
# also: test_guide, test_simulation, test_resume, test_records, test_contrast, test_text_size, test_safe_area, test_ui_sweep
godot --path games/hanafuda-garden
```

## Variant and validation limits
Explicit practice variant: bright, animal, ribbon and plain sets, boar/deer/butterfly, red poetry and blue ribbon combinations; no sake-view special sets, opening hand bonuses, double scoring or multipliers. Table deals containing all four cards of one month are redealt; full competitive regional rules and Japanese localization need review. The save keeps scores between rounds and resumes an unfinished round at the last stable point (start of your move or the Stop / Koi-koi choice); a damaged save falls back to a fresh deal. Cards use original month/plant/type text, not finished illustrated hanafuda artwork.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
