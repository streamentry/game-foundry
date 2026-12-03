# Parlor kit (vendored, v1 — 2026-12-01)

Shared feel layer for the evergreen card/word/logic titles. **Vendored, not linked:** each game holds a copy in `games/<slug>/scripts/kit/` so Godot projects stay independent (no `../` resource paths). Edit here, then run:

```bash
python3 tools/sync_parlor_kit.py <slug> [slug ...]
```

| File | Origin | Purpose |
|---|---|---|
| `motion.gd` | Bridge Isles (tested there) | press/pop/shake/pulse/stagger/sweep/slide/celebrate; `reduced_motion` makes every call instant |
| `feedback.gd` | Bridge Isles | per-event sound + haptics with saved Sound/Vibration toggles; sounds are CC0 Kenney clips built by `tools/store_catalog/sfx.py` (see `docs/qa/sound-library.md`) |
| `display.gd` | Bridge Isles | saved Larger text (×1.25) and High contrast (≥7:1) applied to the whole scene |
| `safe_area.gd` | Bridge Isles | keeps content inside notch/home-indicator insets |
| `skin.gd` | new | font + stylebox + paper-grain helpers so each game builds a distinct identity from tokens |

Identity lives in each game (`scripts/main.gd` tokens + its `DESIGN.md`), never here: the kit supplies feel and accessibility, not a look.
