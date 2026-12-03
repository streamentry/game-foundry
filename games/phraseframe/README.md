# Phraseframe: Rebus Puzzles

Independent Godot 4.7.2 proof of play, not a store release. Decode a familiar English expression from the position, repetition, or spacing of words. Think first, then reveal three choices; retry, ask for a free clue, or skip any picture. A correct choice reveals the visual explanation. A daily picture rotates by UTC day through 18 original typographic fixtures; practice is untimed and unrestricted. Copy challenge places the unsolved clue and three possible answers in the clipboard; the recipient can reply without installing. This is a viral-loop hypothesis, not measured sharing.

Local versioned progress and text-size setting; no account, network, ads, timers, tracking, or purchases. Repeated daily fixtures after 18 days; editorial choices may omit other valid interpretations. English only. Clipboard, font fallback, safe areas, large-text layouts, persistence across physical devices and real accessibility remain unverified. Original SVG placeholder icon, not approved store art. No native export presets.

## Run
Open project.godot in Godot 4.7.2 and F5.
```sh
python3 games/phraseframe/tests/check_content.py
godot --headless --path games/phraseframe --editor --import --quit
godot --headless --path games/phraseframe --script res://tests/test_rules.gd
godot --headless --path games/phraseframe --script res://tests/test_scene.gd
```

See [design](DESIGN.md), [store draft](STORE.md), and [market evidence and decision gates](../../docs/research/phraseframe-opportunity-2026-12-02.md). If exporting later, include content/puzzles.json explicitly.
