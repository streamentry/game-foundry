# Empty Boat

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Empty Boat is a small river run about letting go. Your boat starts loaded with five pieces of ego cargo. Each piece makes the boat wider and heavier, so every bump spins it further off course. You reach the river mouth by letting cargo go, and letting go takes stillness: you cannot shed everything at the start.

## How to play

- Hold **< Left** or **Right >** to nudge the boat across the river. You can also press and drag on the river.
- A **Drop** button works only when the boat is calm. The line above the buttons says why it is not. Calm means:
  - **Fluster is 20 or lower.**
  - **You have released the controls for 1.5 s** (Slow pace: 1.2 s). Any steering restarts that wait.
  - **The last drop has cooled down.** After each drop, the next one waits 3 s (Slow: 2.5 s). The bar under the line shows the wait.
- Dropping is permanent for the run and makes the boat narrower and lighter. Dropping all five at the start does nothing: each drop needs stillness first.
- Each bump raises **Fluster**. Heavy boats fill it faster. Reach the **River mouth** before Fluster reaches 100. Pace can be Slow or Normal; changing it starts a new run.

## Verify

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
cd /Volumes/SANDISK-Data/game-foundry/games/empty-boat
timeout 180 $G --headless --path . --editor --import --quit
timeout 180 $G --headless --path . --script res://tests/test_rules.gd
timeout 180 $G --headless --path . --script res://tests/test_progress.gd
timeout 180 $G --headless --path . --script res://tests/test_scene.gd
```

Each test prints a summary line such as `Empty Boat rules: N checks, M failures` and exits 0 only when M is 0.

## Not built yet

- Phone-width layout check on a real device, and landscape or large-text tours.
- Accessibility pass: screen reader labels, reduced-motion option, and a contrast check of the disabled button text.
- Sound, and any art beyond original shapes.
- Grudge: an item that re-attaches after a bump. Left out to keep the rule small.
- Tuning beyond the six test seeds, and a playtest with adults 40+. Slow pace is more forgiving than Normal on the seeds tried (see `tests/test_rules.gd`).
- Store metadata, icons and export presets.
