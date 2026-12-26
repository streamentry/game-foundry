# Hopstitch art: where it came from

Generated on 2026-12-26 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). Original prompts, no reference pictures, no other game or artist named. Everything else in the store pictures is the real game.

| File | Use | Attempts |
|---|---|---|
| `store/assets/hopstitch/concepts/icon-v2.png` | app icon, Play icon | two concepts; v2 chosen because the star shows which game it is. v1 (loose buttons on felt, no star) was not kept |
| `store/assets/hopstitch/concepts/header-v1.png` | Google Play header, backdrop of the store pictures | one |

A first run of all three hung without drawing: `codex exec` waits for standard input when it runs in the background. Give it `</dev/null`.

`python3 tools/brand/brand_kit.py hopstitch` makes `icon.png`, the Play icon and the header; `python3 tools/brand/store_shots.py hopstitch` makes the pictures. `icon_bg.png` is made by hand afterwards: Android launchers show only the middle two thirds, so the picture is set at 300 of 432 pixels with mirrored edges. **Running the brand kit again overwrites `icon_bg.png`.**

The icon of the first build was drawn by `tools/make_icon.gd`, in the history up to commit c4cad9496.

## Icon prompt (v2)

Square 1024x1024 mobile game app icon. No words, no letters, no numbers, no people, no hands. Full-bleed, no rounded corners, no transparency, no border, no device. A plump six-pointed star cut from deep plum-purple wool felt, with a cream running stitch along its edge, lies on warm blush-pink linen and fills the frame. On the star sit only three large sewing buttons in a gentle curve: coral scalloped, sky blue rounded square, and in front the largest, a glossy cream pearl round button with four holes sewn in a golden X. A thick golden thread leaps over the other two in stitched arcs and ends at the pearl button. Seen from straight above, soft warm side light, deep soft shadows, tactile handmade look, premium, very few elements, strong contrast, must read at 60 px.

## Header prompt

Wide landscape banner picture, 1536x1024. No words, no letters, no numbers, no people, no hands. View from straight above of a haberdasher's table: thick plum-purple wool felt with real fibre texture and small dark eyelets in a neat triangular grid. On the right half, sewing buttons of six different shapes and colours lie in the eyelets: cream pearl round, brass hexagon, coral scalloped, sky blue rounded square, fern green five-petal flower, violet rounded triangle. A golden thread leaps over them in stitched arcs from the lower middle to a large cream pearl button at the upper right. Along the bottom edge a strip of yellow tape measure with tick marks but no numerals. The left half is quiet, darker, almost empty felt so that a title can be placed there later. Soft warm side light, long soft shadows, tactile, crafted, premium, calm, uncluttered.
