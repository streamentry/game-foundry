extends SceneTree
## Rules checks for Empty Boat: letting go needs stillness, cooldowns hold, Slow is never
## stricter than Normal, mass and hitbox behave, invalid input leaves state untouched,
## and saved runs restore only when they are whole.

const Rules = preload("res://scripts/river_rules.gd")
const Stretches = preload("res://scripts/stretches.gd")

const DT: float = 1.0 / 60.0
const CALM_FRAMES: int = 900
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Drifts with no steering until the boat may let go, or gives up after a bound.
func _calm(state: Dictionary) -> Dictionary:
	var s: Dictionary = state
	for i in range(CALM_FRAMES):
		if Rules.can_let_go(s):
			return s
		s = Rules.step(s, DT, 0)["state"]
	return s


func _drift(state: Dictionary, frames: int) -> Dictionary:
	var s: Dictionary = state
	for i in range(frames):
		s = Rules.step(s, DT, 0)["state"]
	return s


func _initialize() -> void:
	var fresh: Dictionary = Rules.new_run(0, "normal")
	expect(Rules.new_run(0, "normal") == fresh, "same stretch and pace give the same fresh run")
	expect(Rules.new_run(3, "normal") != fresh, "different stretches give different runs")
	expect(Rules.new_run(0, "warp")["pace"] == "normal", "unknown pace falls back to normal")
	expect(Rules.new_run(999, "normal")["index"] == Stretches.COUNT - 1, "stretch index clamps to the last stretch")
	expect((fresh["struck"] as Array).size() == (Stretches.config(0)["boats"] as Array).size(), "one hit flag per boat")

	# Stillness gate at the start, with the reason given.
	expect(not Rules.can_let_go(fresh), "a fresh boat cannot let go at the start")
	for item in Rules.ITEMS:
		var at_start: Dictionary = Rules.shed(fresh, item)
		expect(not at_start["ok"] and at_start["state"] == fresh, "start-of-run drop of %s is refused and unchanged" % item)
	expect(Rules.shed(fresh, "title")["reason"] == "still steering", "start-of-run refusal says still steering")
	expect(Rules.letting_go_hint(fresh).begins_with("Steering."), "start-of-run line explains the drift wait")

	# Hitbox and mass shrink with every piece let go.
	var calm: Dictionary = _calm(fresh)
	expect(Rules.can_let_go(calm), "a boat that drifts long enough may let go")
	var walker: Dictionary = calm
	var last_radius: float = Rules.hitbox_radius(walker)
	var last_mass: float = Rules.total_mass(walker)
	for item in Rules.ITEMS:
		walker = _calm(walker)
		var dropped: Dictionary = Rules.shed(walker, item)
		expect(dropped["ok"], "calm boat can drop %s" % item)
		walker = dropped["state"]
		expect(Rules.hitbox_radius(walker) < last_radius, "dropping %s shrinks the hitbox" % item)
		expect(Rules.total_mass(walker) < last_mass, "dropping %s lowers mass" % item)
		last_radius = Rules.hitbox_radius(walker)
		last_mass = Rules.total_mass(walker)
	expect(is_equal_approx(Rules.total_mass(walker), Rules.HULL_MASS), "an empty boat has hull mass only")

	# Permanent shedding, never mutating on failure.
	var once: Dictionary = Rules.shed(calm, "title")
	expect(once["ok"], "a carried title can be dropped once calm")
	var gone: Dictionary = once["state"]
	expect(not (gone["cargo"] as Array).has("title") and (gone["shed"] as Array).has("title"), "a dropped title leaves cargo and is recorded")
	expect(Rules.shed(gone, "title")["reason"] == "not carried", "dropping the same item again says not carried")
	expect(not Rules.shed(calm, "dragon")["ok"], "an unknown item is refused")
	expect(Rules.step(gone, DT, 0)["state"]["shed"] == gone["shed"], "a drop stays dropped across steps")

	# Steering restarts the drift window; a shorter drift is still refused.
	var steering: Dictionary = Rules.step(calm, DT, 1)["state"]
	var steer_try: Dictionary = Rules.shed(steering, "trophy")
	expect(steer_try["reason"] == "still steering" and steer_try["state"] == steering, "a drop while steering is refused and unchanged")
	expect(Rules.letting_go_hint(steering).begins_with("Steering."), "steering line names the controls")
	expect(Rules.shed(_drift(steering, 20), "trophy")["reason"] == "still steering", "a drift shorter than the window is refused")
	expect(Rules.can_let_go(_drift(steering, 120)), "a drift longer than the window allows letting go")

	# Stillness progress rises while the boat is left alone.
	var ratio_before: float = Rules.stillness_ratio(steering)
	var ratio_after: float = Rules.stillness_ratio(_drift(steering, 30))
	expect(ratio_after > ratio_before, "the stillness bar rises while the controls are left alone")
	expect(Rules.stillness_ratio(_drift(steering, 400)) == 1.0, "the stillness bar caps at full")

	# Fluster gate at and above the threshold.
	var fluttered: Dictionary = calm.duplicate(true)
	fluttered["fluster"] = Rules.CALM_FLUSTER + 0.5
	var flustered_try: Dictionary = Rules.shed(fluttered, "armour")
	expect(flustered_try["reason"] == "too flustered" and flustered_try["state"] == fluttered, "a drop above the fluster threshold is refused")
	var at_threshold: Dictionary = calm.duplicate(true)
	at_threshold["fluster"] = Rules.CALM_FLUSTER
	expect(Rules.shed(at_threshold, "armour")["ok"], "fluster exactly at the threshold allows a drop")

	# Cooldown between drops.
	var cooling: Dictionary = Rules.shed(calm, "title")["state"]
	var too_soon: Dictionary = Rules.shed(cooling, "trophy")
	expect(too_soon["reason"] == "wait" and too_soon["state"] == cooling, "a second drop straight after the first waits")
	expect(Rules.shed(_drift(cooling, 60), "trophy")["reason"] == "wait", "the cooldown holds for most of its length")
	expect(Rules.shed(_drift(cooling, 200), "trophy")["ok"], "the cooldown ends and the next drop is allowed")

	# Invalid input is refused with the state unchanged.
	for bad_dt in [0.0, -1.0, NAN, INF, 0.6]:
		var rejected: Dictionary = Rules.step(fresh, bad_dt, 0)
		expect(not rejected["ok"] and rejected["state"] == fresh, "step rejects dt %s" % str(bad_dt))
	for bad_steer in [2, -2]:
		expect(not Rules.step(fresh, DT, bad_steer)["ok"], "step rejects steer %d" % bad_steer)
	var won_state: Dictionary = fresh.duplicate(true)
	won_state["status"] = "won"
	expect(not Rules.step(won_state, DT, 0)["ok"] and Rules.shed(won_state, "title")["reason"] == "run over", "a finished run refuses steps and drops")

	# Slow is never stricter than Normal for letting go.
	expect(Rules.DRIFT_WINDOW["slow"] <= Rules.DRIFT_WINDOW["normal"], "Slow drift window is no longer than Normal")
	expect(Rules.DROP_COOLDOWN["slow"] <= Rules.DROP_COOLDOWN["normal"], "Slow cooldown is no longer than Normal")

	# Steering moves the boat and respects the banks.
	var right: Dictionary = fresh
	for i in range(30):
		right = Rules.step(right, DT, 1)["state"]
	expect(float(right["x"]) > float(fresh["x"]), "steer right moves the boat right")
	var edge: Dictionary = fresh
	for i in range(900):
		edge = Rules.step(edge, DT, 1)["state"]
	var bank: Vector2 = Rules.bank_at(edge, float(edge["dist"]))
	expect(float(edge["x"]) <= bank.y - Rules.hitbox_radius(edge) + 0.001, "the boat stays inside the right bank")

	# Pace: Slow scrolls slower.
	var slow_run: Dictionary = Rules.new_run(0, "slow")
	var normal_run: Dictionary = Rules.new_run(0, "normal")
	for i in range(60):
		slow_run = Rules.step(slow_run, DT, 0)["state"]
		normal_run = Rules.step(normal_run, DT, 0)["state"]
	expect(float(normal_run["dist"]) > float(slow_run["dist"]), "Normal scrolls faster than Slow")

	# Collisions: once per boat, heavier cargo knocks harder, and Fluster caps.
	var placed: Dictionary = _with_boat_on(fresh)
	var heavy: Dictionary = Rules.step(placed, DT, 0)["state"]
	expect(int(heavy["hits"]) == 1, "a boat on the player registers one hit")
	var empty: Dictionary = calm
	for item in Rules.ITEMS:
		empty = Rules.shed(_calm(empty), item)["state"]
	var light: Dictionary = Rules.step(_with_boat_on(empty), DT, 0)["state"]
	expect(float(heavy["fluster"]) > float(light["fluster"]), "heavy cargo raises more Fluster than an empty boat")
	expect(float(heavy["lock"]) > float(light["lock"]), "heavy cargo loses steering for longer")
	var stuck: Dictionary = heavy
	for i in range(30):
		stuck = Rules.step(stuck, DT, 0)["state"]
	expect(int(stuck["hits"]) == 1, "a boat that stays overlapped counts once")
	var overflowing: Dictionary = _with_boat_on(fresh)
	overflowing["fluster"] = Rules.FLUSTER_MAX - 0.5
	var burst: Dictionary = Rules.step(overflowing, DT, 0)["state"]
	expect(Rules.is_over(burst) and not Rules.is_won(burst), "Fluster maxing out loses the run")
	expect(float(burst["fluster"]) == Rules.FLUSTER_MAX, "Fluster caps at its maximum")
	expect(float(burst["peak"]) <= Rules.FLUSTER_MAX, "the recorded peak never exceeds the cap")

	# Margin is 100 minus the highest Fluster reached.
	expect(is_equal_approx(Rules.margin(fresh), Rules.FLUSTER_MAX), "a run with no bumps has full margin")

	# Restore: a whole running save comes back; anything malformed returns {}.
	var moving: Dictionary = fresh
	for i in range(120):
		moving = Rules.step(moving, DT, 1)["state"]
	var restored: Dictionary = Rules.restore(moving)
	expect(restored == moving, "a running save restores to the same state")
	var wrong_index: Dictionary = moving.duplicate(true)
	wrong_index["index"] = "two"
	expect(Rules.restore(wrong_index).is_empty(), "a save with a text index is rejected")
	var wrong_cargo: Dictionary = moving.duplicate(true)
	wrong_cargo["cargo"] = ["title", "title"]
	expect(Rules.restore(wrong_cargo).is_empty(), "a save with duplicate cargo is rejected")
	var short_struck: Dictionary = moving.duplicate(true)
	(short_struck["struck"] as Array).pop_back()
	expect(Rules.restore(short_struck).is_empty(), "a save with the wrong number of boat flags is rejected")
	var finished: Dictionary = moving.duplicate(true)
	finished["status"] = "won"
	expect(Rules.restore(finished).is_empty(), "a finished run is not restored")
	var past_end: Dictionary = moving.duplicate(true)
	past_end["dist"] = 1.0e9
	expect(Rules.restore(past_end).is_empty(), "a distance past the stretch end is rejected")

	print("Empty Boat rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Moves the player onto the first boat's row and lane, so the next step is a bump.
func _with_boat_on(state: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	var boat: Dictionary = Rules.boats(state)[0]
	next["dist"] = float(boat["y"])
	next["x"] = Rules.ai_x(next, boat)
	next["vx"] = 0.0
	return next
