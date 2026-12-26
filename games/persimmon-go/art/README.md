# Persimmon Go art: where it came from

Generated on 2026-12-26 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game or artist named, no outside reference picture. Everything else in the store pictures is the real game.

| File | Use | Attempts |
|---|---|---|
| `store/assets/persimmon-go/concepts/icon-v1.png` | app icon, Play icon | one: right the first time |
| `store/assets/persimmon-go/concepts/header-v1.png` | Google Play header | one |

Both were painted over exact layouts drawn by `make_guides.py` (`guides/icon.png`, `guides/header.png`), so every stone stands on a crossing. The icon is the game's first position: a white stone with one breath left, above it.

Order: `python3 tools/brand/brand_kit.py persimmon-go`, then `python3 games/persimmon-go/art/make_header.py` and `make_android_icon.py` (the brand kit overwrites their files), then `python3 tools/brand/store_shots.py persimmon-go`.

## Icon prompt

Repaint the attached flat layout as a premium photographic mobile game app icon. Keep the geometry EXACTLY: one big ripe persimmon seen from straight above filling most of the square, the same five vertical and five horizontal thin grooves cut into its skin as a small board, the same four stones exactly on those crossings: black, white, black in a row and one black directly below the white one. The crossing directly above the white stone stays EMPTY. Glossy taut deep-orange persimmon skin; crisp dark brown grooves; matte slate black stones; a polished clam-shell white stone, the brightest thing in the picture; the four-lobed calyx at the top; plain deep aubergine background; warm window light from the upper left. No words, letters, numbers, hands or device.

## Header prompt

Repaint the attached flat layout as a premium photographic banner. Keep the geometry of the board at the right EXACTLY: nine by nine thin dark lines and every stone on the same crossing. Glossy persimmon-orange lacquer slab with a dark edge, matte slate and clam-shell stones; the left 40 percent pale ash-coloured handmade paper, almost empty, with one ripe persimmon partly out of the frame near the lower left corner and a dark wooden bowl of black stones near the upper left. Soft warm window light. No words, letters, numbers, people or hands.
