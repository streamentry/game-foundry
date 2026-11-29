# The Second Arrow (MM-002)

Godot 4.7.2 prototype for research, not a release; demand and 40+ age fit not validated.

Based on the parable of the two arrows (Sallatha Sutta) as a metaphor: the first arrow is pain that happens to you, and what you add afterwards is up to you. This game describes what the player does, and makes no health, mood or cognition claims.

## How to play

- **First Arrows** (Cold, Illness, Loss, Injury) arrive on a schedule and always land. You cannot stop them. The gaps vary by seed: some arrive close together, some follow a long lull.
- A telegraph shows the next arrow and how long until it lands. Press **ABSORB** during that window to accept it. It still costs a little steadiness, and it brings one or two Second Arrows. Doing nothing brings two or three.
- **DODGE (brace)** does not stop the First Arrow. It brings four to six Second Arrows, and they move faster.
- **Second Arrows** (Panic, Blame, Why me?, Revenge, and more) drift toward the centre. Some curve or wobble, but every one stays within the same tap reach. Each wave draws four labels from a pool of ten. Tap one, or press **DISSOLVE NEAREST**, before it arrives. Each one that reaches you costs steadiness and spawns more.
- Survive 10 waves to win. Steadiness at zero ends the run. **Pace** (Slow or Normal) changes arrow speed and wave spacing; changing it starts a new run.

## What the seed changes

Each run draws from a seeded schedule, so runs differ in timing and load, and the choice rule never changes.

- First Arrow gaps on Normal: a quarter are close pairs (3.5–4.5 s), half are steady (5–7 s), a quarter are lulls (7.5–9 s). Slow multiplies every gap by 1.5.
- Second Arrows per landing: absorb 1–2, untouched 2–3, dodge 4–6.
- Speed: a normal Second Arrow moves at 0.85–1.15 of the pace speed; a dodged one is hot at 1.8–2.2.
- Shape: about a third curve (up to 0.3 rad of turn over the approach), and about a third sway (up to 0.1 rad). Only the angle changes, not the distance to the centre.
- The First Arrow schedule uses its own random stream, so it does not depend on what you do. Second Arrow shape and the labels they draw do.

### Outcome distribution (local, 20 seeds: 101 to 234 in steps of 7)

- Slow, absorb and dissolve (one tap every 2 s, nearest arrow): all 20 win. Time to win min 75.00 s, median 87.87 s, max 99.25 s (18 distinct). Second Arrows dissolved min 12, median 15, max 18 (7 distinct).
- Normal, absorb and dissolve: lowest steadiness min 18.37, median 18.81, max 19.00.
- Final steadiness is 19.00 on every Slow win, because the last landing costs one and the ridge clears before regeneration. It is not used as the seed measure.
- Slow, dodge every time: all 20 lose.

## Verify

```bash
godot --headless --path games/second-arrow --editor --import --quit
godot --headless --path games/second-arrow --script res://tests/test_rules.gd
godot --headless --path games/second-arrow --script res://tests/test_progress.gd
godot --headless --path games/second-arrow --script res://tests/test_scene.gd
```

Last local run (Godot 4.7.2 stable, macOS): test_rules 5275 checks, 0 failures (exit 0); test_progress 18 checks, 0 failures (exit 0); test_scene 21 checks, 0 failures (exit 0, five repeats). The rules tests show that dodging every time loses on the same seeds where absorbing and dissolving wins, that First Arrows land under every policy, and that Slow is winnable with one deliberate tap every 2 seconds.

## Not built yet

- Hand-drawn art, sound, haptics, and any reduced-motion setting beyond the static telegraph.
- Playtests with adults 40+ (the 5-minute unguided test named in the mindful-mechanics brief).
- Tuning from real tap timing; the tap cadence in tests is a model, not a measurement.
- Save of in-progress runs (only pace and run counts persist).
- Export presets, store listing, icon, and privacy declaration.
