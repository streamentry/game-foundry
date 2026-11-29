extends RefCounted
## Test-only player policies. They read the same rules as the game and never change them.
##   keep:    autopilot steering, never lets go of anything.
##   steady:  autopilot, but never leaves the controls alone (constant steering).
##   drifter: autopilot steers only near boats, and lets go of the first item whenever allowed.

const Rules = preload("res://scripts/river_rules.gd")

const DT: float = 1.0 / 30.0
const MAX_FRAMES: int = 30 * 400
const LOOK_AHEAD: float = 30.0
const LOOK_BEHIND: float = 8.0
const SIDE_STEP: float = 10.0
const SAFETY: float = 5.0


## Reactive lane picker: stay put unless a boat is near, then pick the side with less danger.
static func autopilot(state: Dictionary) -> int:
	var here: int = danger(state, float(state["x"]))
	if here == 0:
		return 0
	var best: int = here
	var steer: int = 0
	var left: int = danger(state, float(state["x"]) - SIDE_STEP)
	if left < best:
		best = left
		steer = -1
	var right: int = danger(state, float(state["x"]) + SIDE_STEP)
	if right < best:
		steer = 1
	return steer


static func danger(state: Dictionary, x: float) -> int:
	var radius: float = Rules.hitbox_radius(state)
	var count: int = 0
	for boat in Rules.boats(state):
		var by: float = float(boat["y"]) - float(state["dist"])
		if by < -radius - LOOK_BEHIND or by > LOOK_AHEAD:
			continue
		var bx: float = Rules.ai_x(state, boat)
		if absf(bx - x) < radius + float(boat["r"]) + SAFETY:
			count += 1
	return count


static func first_allowed_drop(state: Dictionary) -> Dictionary:
	for item in Rules.ITEMS:
		if (state["cargo"] as Array).has(item):
			var attempt: Dictionary = Rules.shed(state, item)
			if attempt["ok"]:
				return attempt
	return {"ok": false, "reason": "none", "state": state}


## Plays one whole run on a stretch. Returns the final state, drops made and frames used.
static func play(index: int, pace: String, policy: String) -> Dictionary:
	var state: Dictionary = Rules.new_run(index, pace)
	var drops: int = 0
	var flip: int = 1
	var frames: int = 0
	while not Rules.is_over(state) and frames < MAX_FRAMES:
		var steer: int = autopilot(state)
		if policy == "steady" and steer == 0:
			flip = -flip
			steer = flip
		if policy == "drifter":
			var dropped: Dictionary = first_allowed_drop(state)
			if dropped["ok"]:
				state = dropped["state"]
				drops += 1
		state = Rules.step(state, DT, steer)["state"]
		frames += 1
	return {"state": state, "drops": drops, "frames": frames}
