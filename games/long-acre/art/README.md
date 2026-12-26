# Long Acre art: where it came from

Generated on 2026-12-26 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). Original prompts, no reference pictures, no other game or artist named. Everything else in the store pictures is the real game.

| File | Use | Attempts |
|---|---|---|
| `store/assets/long-acre/concepts/icon-v1.png` | app icon, Play icon | two concepts (A, B); A chosen for its bolder dashes and the flax border. A photograph-like test picture before them was not used |
| `store/assets/long-acre/concepts/header-v1.png` | Google Play header, backdrop of the store pictures | one picture; two runs ended before drawing, the third drew it but could not save it, so it was recovered from the run log |

`python3 tools/brand/brand_kit.py long-acre` makes `icon.png`, the Play icon and the header from them. `icon_bg.png` is made by hand afterwards: Android launchers show only the middle two thirds, so the picture is set at 280 of 432 pixels with mirrored edges. **Running the brand kit again overwrites `icon_bg.png`.**

The icon of the first build (a flat drawing made by a script) is in the history up to commit e6e3a1d07.

## Icon prompt

Square 1024x1024 mobile game app icon, full-bleed, no rounded corners, no transparency, no words, no letters, no numbers. Aerial view from straight above, warm low evening sun from the upper left, crisp hand-crafted miniature landscape look with real depth, premium polish, must read at 60 px. ONE large square golden wheat field fills the middle, ploughed in bold diagonal furrows. Thick rounded dark green clipped hedges run along its LEFT, TOP and BOTTOM sides, casting long soft shadows. The RIGHT side has NO hedge: only a short row of three bright orange-red dashes on the grass where the last hedge will go. A round cream wooden post stands at each of the four corners of the wheat field. Around it, partly cropped by the edges, calm neighbouring fields: a soft blue flax field and a pale cream bare field, separated by grass. Simple shapes, few details, strong contrast, no buildings, no people, no roads.

## Header prompt

Wide landscape banner picture, 1536x1024, no words, no letters, no numbers. Aerial view from straight above in warm low evening sun from the upper left: a patchwork of perfectly square fields on a regular grid, divided by thick rounded dark green clipped hedges with long soft shadows and a round cream wooden post at every grid corner. Some fields are golden wheat with bold diagonal furrows, some are soft blue flax with neat rows of darker blue clumps, some are bare pale cream earth. One or two hedges are missing. Hand-crafted miniature landscape look, premium, calm, uncluttered. The left half is darker and quieter, mostly bare earth and grass in shade, so that a title can be placed there later. No buildings, no people, no roads, no text.
