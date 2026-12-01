# Pinochle Parlor

Independent offline Godot 4.7.2 / GDScript engineering playtest. Original UI, no network, account, ads, payments, gambling, publishing or production approval.

## Play
Two-player single-deck practice variant against a computer. A 48-card deck contains two copies of A, 10, K, Q, J, 9 in each suit. Deal 12 each, reveal trump from stock bottom. Score opening-hand melds once, then play 24 tricks. While stock remains, follow-suit is optional; winner draws first and leads next. After stock ends, follow suit and beat the lead if able; otherwise trump if possible. Trick values A=11,10=10,K=4,Q=3,J=2,9=0, last trick +10. Highest combined meld/trick points wins the deal.

## Run
```bash
godot --headless --path games/pinochle-parlor --editor --import --quit
godot --headless --path games/pinochle-parlor --script res://tests/test_rules.gd
godot --headless --path games/pinochle-parlor --script res://tests/test_scene.gd
godot --path games/pinochle-parlor
```

## Variant and validation limits
Explicit simplified practice variant, not standard tournament or double-deck auction Pinochle. No bidding, partner play, mid-deal meld declarations, exchange of trump nine, or match persistence beyond completed-deal records. Opening meld categories: trump run 150, royal marriage 40, common marriage 20, arounds A/K/Q/J=100/80/60/40, pinochle 40, trump nine 10; count single/double melds linearly, reuse across categories, subtract run marriages to avoid double-counting within run/marriage. Computer uses visible legal-play heuristic only. Native player review needed.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
