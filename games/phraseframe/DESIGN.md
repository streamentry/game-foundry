# Phraseframe — a tiny newspaper puzzle gallery

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Emotional promise:** the quiet pleasure of seeing a familiar expression in a completely different way. The signature moment is the typographic clue becoming obvious after a short explanation, not a reward animation.

## Visual identity
- Ink #253D46 on paper #F8F0DF: editorial warmth and strong legibility.
- Deep rust #9A452B for masthead; green #286047 for solved state with explicit text and check mark, never color alone.
- Framed ivory artwork #FFFAF0; whitespace is itself the mechanic.
- System UI sans for controls; system monospace for the clue so spacing carries meaning. Font fallback is unverified; a licensed embedded face and layout testing are release requirements.
- Portrait 414×896 design basis, scrollable controls, minimum 54 logical pixels for tap targets, base 21px buttons and a larger-text option for answers/status. Clue stays 28px pending width/large-text redesign. No motion required to solve.

## First minute
See the clue immediately. Think, reveal three possible phrases, tap, then read the explanation. No score penalty for guessing; hint and next picture always available. A friend can answer the copied challenge in chat without installing.

## Before production
Verify screenshots at 375×667, 414×896 and tablets; notch/safe area, native text scaling, high contrast and nonvisual equivalents that do not reveal the answer. Test clipboard in chat apps (spacing and line breaks), screen readers, real 40–49 / 50–64 / 65+ participants, error recovery, and clear localization boundaries. Add independently reviewed fonts, new content and deliberate restrained motion only after validated return. No streak loss, lives, paid hints or dark patterns.

## Journey, feedback and settings (game-improve 2026-12-05)
- **Gallery journey:** practice caption reads "Picture 03 / 18 · 5 read". A picture counts once whether read in practice or daily. "Next picture" skips to the next unread picture and wraps; when all 18 are read the status says so calmly.
- **Wrong guesses:** a wrong choice is marked "✗" and disabled for that visit, so the player sees what is ruled out by symbol and state, not colour. Copy: "Not this one. Look again at the position and spacing."
- **READ stamp:** a solved picture shows a rust "✓ READ" stamp on the card and a green card border (symbol + word, not colour alone). Fresh solve: one 0.3 s scale/fade settle to rest; instant with Calm motion on. No flashes.
- **Settings:** Larger text and Calm motion, both persisted in `user://phraseframe_v1.cfg` (`large`, `calm`; old saves without `calm` load with it off). Disabled text is #4A5A61 (5.27:1 on #EADBC4); see `tests/test_contrast.gd`. Content is inset by the device safe area (`scripts/safe_area.gd`, vendored template copy).

## Key events (E2 definitions only — no game-specific event-funnel analytics is collected)

first launch · picture open (practice/daily) · choices shown · hint shown · wrong guess · solve · daily opened · challenge copied · gallery complete.
