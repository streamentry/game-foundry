# Slowstep (MM-009)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Status: Godot 4.7.2 playtest-ready prototype, **not release approved**. Demand, adults 40+ fit and device behaviour are not validated. See `docs/playtest.md` and the QA checklist in `docs/game-qa-master-checklist.md`.

Slowstep is a walking-meditation cadence game. Each step paints a brush mark on an ink-wash landscape. Steady, even steps paint clean strokes. Rushed or uneven steps smudge the painting. A walk ends after a set number of steps. Finished walks are kept in a gallery where you can open and look at them again. There is no score, streak or step ranking.

## How to play

- Choose a walk length before you begin: **Short** (20 steps), **Medium** (40) or **Long** (80). The length locks once the walk has started.
- Tap **Step**, or press the space bar, each time your foot lands. Each step paints the next piece of a landscape in ink, starting from blank paper.
- A clean, even step inks its piece. A loose step washes it in grey. A rushed or uneven step leaves a grey blot where its piece would have gone.
- Leaving the app (switching away or pausing it) during a walk also leaves a blot.
- **New walk** starts the next walk after a finished one. Once a walk has started, its length is shown as a label.
- A fresh install opens straight onto the walk; the first tap on Step is the first step. When a walk is finished, a small round seal with the walk number settles into the corner of the painting.
- **Menu** holds the pace for new walks (Normal or Slow), text size (100%, 125%, 150%), Reduce motion, High contrast, **Restart this walk** (asks first: the painting so far is lost), the Gallery and How to play.
- In the **Gallery**, open a painting to see it redrawn from its saved steps. **Delete painting** asks for confirmation and cannot be undone. The Gallery keeps the last 60 walks.
- Each walk paints a different picture: hills, a river, a forest edge, a coast, a village or a mountain pass. The walk caption and the Gallery name the landscape, and the Gallery says which of the six you have painted. The same walk always repaints identically from its saved steps.

## Safety note for any future real version

- The real version must encourage looking up, not at the screen. Prompts should be heard or felt as much as read.
- It must never prompt, vibrate or ask for attention while the player is crossing a road or near traffic.
- Sensor use would need its own privacy review and explicit permission. This prototype has none of it.

## Scope of this prototype

Steps are simulated by taps. The prototype does not request GPS, pedometer, motion or microphone access, makes no gameplay network calls and includes no game-specific event-funnel analytics or accounts. The save file is `user://slowstep_save.json` on the device. The rules take timestamps as input, so a real step sensor could feed the same calls later.

## Layout

- Portrait: header, painting, Step, progress, message, then walk options. The painting has a fixed share of the screen height, so Step never moves during a walk.
- Landscape: painting on the left, controls on the right in their own scroll area.
- Overlays and scroll areas follow the Godot safe area (`scripts/safe_area.gd`). Tested at 320×568 through 1366×1024, at 100% and 150% text.

## Verify

Run from `games/slowstep/` (the Godot binary is at `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`):

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t; echo "exit $?"; done
```

Screenshots (not headless; needs a GPU, about two minutes). `tests/capture_gallery.gd` saves one Gallery view the same way:

```sh
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- "$PWD/docs/screenshots"
```

Each test prints a summary line such as `Slowstep rules: 57 checks, 0 failures` and exits 0 only when there are no failures. The suites:

- `test_rules.gd`: cadence bands, rushed and erratic steps, the twist on one seed, prompts, timestamps, app switches and replay.
- `test_walks.gd`: walk lengths and seeds, the twist on ten seeds at all three lengths (both paces), Slow never stricter than Normal on six or more traces, prompt spacing, heavy walks and the hint threshold, six landscape families.
- `test_copy.gd`: How to play names controls only and contains no hidden-rule word; prompts stay clear of those words; hints appear only after repeated heavy walks; the store draft is within limits.
- `test_progress.gd`: save round trip, resume after restart, gallery limit of 60, redraw from saved records, delete, corrupt and wrong-typed files, version 1 migration and future versions.
- `test_scene.gd`: controls and their names, Step and the space bar, leaving the app (focus-out and pause notifications) smudging only during a walk, restart behind a confirm, length as a label during a walk, settings, Reduce motion, finishing a walk into the gallery, redraw, delete with confirmation, relaunch, and a touch drag over the painting that must not scroll the page.
- `test_contrast.gd`: every text colour pair in `scripts/palette.gd` is at least 4.5:1, and every High contrast pair at least 7:1.
- `test_contrast_mode.gd`: the High contrast toggle saves, survives relaunch, strengthens the marks and leaves the rules unchanged.
- `test_seal.gd`: the eased stroke fade and the finishing seal (rest value exactly 1.0, instant with Reduce motion, shown in the Gallery view).
- `test_landscapes.gd`: landscape display names, the Gallery collection line and the named captions.
- `test_layout.gd`: ten viewports at 100% and 150% text, buttons at least 48 px and not overlapping, fonts at least 16 px, text not cut off.
- `test_step_stable.gd`: Step keeps the same rectangle (to 1 px) from before the first step through the walk, the chooser hiding, prompts, pause and resume, at five viewports and 100% and 150% text; every tap is a click at the Step position seen before the walk.
- `test_fold.gd`: the board and primary controls fit on the first screen at 100%, and the board stays at least 40% visible at 150%.

## Not validated

- Real-device touch, screen reader use (VoiceOver, TalkBack), notched screens and one-handed play. The Godot 4.7.2 simulator library is x86_64 only, so device items are blocked.
- Adults 40+ playtests for pace, legibility, prompt wording and whether the timing effect is found unaided.
- Demand, search terms and store performance.
- Sound and haptics are not built.
- Store icon and screenshots are not made; the export uses the Godot default icon.
- Translations: none. The store copy is English only and not reviewed by the account owner.

## Credits

Figtree by The Figtree Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).
