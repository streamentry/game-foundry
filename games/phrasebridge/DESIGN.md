# Phrasebridge — design direction (prototype)

**Promise:** The pleasure of realizing two ordinary words have an unexpected connection. A small editorial puzzle you would happily leave on the breakfast table. Adults 40+ first; no age-specific marketing claims.

## Identity
Paper #F6F0E4, ink #202E36, editorial navy #193A48, deep teal #17665D, pale jade #D6E8DE, ochre #B76A24 for keyboard focus. Word tiles are tactile porcelain rather than candy. The bridge symbol has five nodes linked by an arch. Use native fallback sans during prototype; production typography requires a reviewed OFL editorial serif + accessible sans pairing. No stock art or competitor trade dress.

## Interaction
The vertical five-word bridge keeps endpoints and all three numbered middle spaces visible together. Six alphabetically sorted bank tiles, at least 48 logical px tall, no drag requirement, no timer. Tap a space to work from either end, choose a tile, check, and reveal all four phrases only on completion. Color is redundant with text and disabled state. Undo, optional explicit hints, clear and practice remain available. Mobile uses a scrollable layout, with full-device safe-area and dynamic type QA pending. Check contrast, 375×667 and 414×896 captures, larger text, VoiceOver/TalkBack and 40+ player usability before release.

## Signature moment (implemented 2026-12-05, sound/haptics not yet)
On a successful check the four connectors between the five rows fade in one after another (modulate only, 160 ms each, 110 ms stagger, under 500 ms) and name each phrase ("✓  rainbow"). Calm motion shows the final state instantly. No porcelain click or haptics yet.

## Link marks and settings (2026-12-05)
- Connectors read "│" at rest. After a wrong check they read "✓  holds" or "○  open" (symbol and word, never colour alone) until any word moves.
- Practice shows "Bridges built: n of 21" (derived from saved records) and a ✓ on built bridges; Next practice skips to the next unbuilt one.
- Two persisted toggles at the bottom: Calm motion and Larger text (×1.2, never below 16 px). Saved under a `settings` key; older saves load with both off.
- Content sits inside the device safe area (vendored `scripts/safe_area.gd`); the paper background stays full-bleed.

## Key events (E2; nothing is collected or sent)
First launch, daily open, practice open, word placed, check (pass/fail with link count), hint, undo, clear, bridge complete, copy puzzle, copy result, setting changed. These name the moments a future opt-in measurement plan would cover; this build records none of them. Avoid streak loss, punitive mistakes, countdowns, reward currencies and endless feed.

## Screenshots (copy only; never fake captures)
1. "Can you bridge RAIN and FAST?"
2. "Every two words make a phrase."
3. "A small daily aha."
4. "Send a puzzle to someone you love."
5. "No rush. Play your way."
Use actual tested screenshots. Do not promise fresh daily content beyond the finite rotation in this build.
