# Millpond art: where it came from

Generated on 2026-12-26 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game or artist named, no outside reference picture. Everything else in the store pictures is the real game.

| File | Use | Attempts |
|---|---|---|
| `store/assets/millpond/concepts/icon-v3.png` | app icon, Play icon | three concepts. v1: a line and a stone in the middle of the board, where Nine Men's Morris has neither. v2: dark stones beside the points. v3: right |
| `store/assets/millpond/concepts/header-v2.png` | Google Play header, backdrop of the store pictures | two. v1 had the same line through the middle |

**The lesson:** draw the exact board first. `make_guides.py` writes `guides/icon.png` and `guides/header.png`; v3 and v2 are repaints of them (`codex exec -i guides/icon.png -- "<prompt>" </dev/null`).

Order: `python3 tools/brand/brand_kit.py millpond` (icon, Play icon, a plain header), then `python3 games/millpond/art/make_header.py` (the header with the whole board clear of the title), then `python3 tools/brand/store_shots.py millpond` (pictures). `icon_bg.png` is made by hand afterwards: Android launchers show only the middle two thirds, so the picture is set at 300 of 432 pixels with mirrored edges and `icon_fg.png` is empty. **Running the brand kit again overwrites both, and the header.**

## Icon prompt (v3)

Repaint the attached flat layout as a premium photographic mobile game app icon. Keep the geometry EXACTLY: the same three nested squares, the same four short connecting lines that stop at the innermost square, the same five stones at the same places and sizes. The inside of the innermost square stays completely empty: no line and no stone there. Materials: the ground is a thick dark blue-grey slate slab seen from straight above, with fine layered texture; the white lines are chalk-white grooves cut in the slate; the three big light stones along the top are smooth water-worn pale limestone pebbles, each with one darker band; the turquoise line under them is a groove filled with bright shining turquoise water; the two dark stones are polished black basalt pebbles, each with one pale ring. A few small clear water drops on the slate. Soft warm morning light from the left, deep soft shadows, crisp, tactile, very strong contrast so it reads at 60 px. Full-bleed, no rounded corners, no border, no transparency, no words, no letters, no numbers, no hands, no device.

## Header prompt (v2)

Repaint the attached flat layout as a premium photographic banner. Keep the geometry of the board on the right EXACTLY: the same three nested squares, the same four short connecting lines that stop at the innermost square, every stone at the same place and of the same kind. The inside of the innermost square stays completely empty: no line and no stone there. Materials: a dark blue-grey slate slab seen from straight above at the edge of a still teal mill pond in early morning; white lines are chalk-white grooves cut in the slate; light stones are smooth pale limestone pebbles with one dark band; dark stones are polished black basalt pebbles with one pale ring; the turquoise line along the top is a groove filled with bright shining turquoise water. The left third is quiet and almost empty: wet slate running into calm dark water with one or two soft ripples and a single reed blade, so a title can be placed there. Low warm light from the left, long soft shadows, tactile, calm, uncluttered, brighter than a night scene. No words, no letters, no numbers, no people, no hands.
