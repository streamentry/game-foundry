extends SceneTree
## Rule checks for The Second Arrow. Pure logic only: no scene, no Input.

const Rules = preload("res://scripts/second_arrow_rules.gd")

const POLICY_NOTHING: int = 0
const POLICY_ABSORB: int = 1
const POLICY_DODGE: int = 2
const TICK: float = 0.25
const TIME_LIMIT: float = 400.0
const SEEDS: Array = [11, 23, 37]
const NORMAL_COOLDOWN: float = 2.0
const SLOW_COOLDOWN: float = 2.0
const FAIR_SEED_COUNT: int = 20
const FIRST_SEED: int = 101
const SEED_STEP: int = 7
const SCHEDULE_HORIZON: float = 60.0
const TOLERANCE: float = 0.0001
const TAP_TOLERANCE: float = 0.1
const DISTINCT_OUTCOMES: int = 5

var checks: int = 0
var failures: int = 0
var fair_seeds: Array = []
var slow_absorb_runs: Array = []
var normal_absorb_runs: Array = []
var slow_wins: Array = []
var close_gaps: int = 0
var lull_gaps: int = 0
var curved_arrows: int = 0
var wobbling_arrows: int = 0
var labels_seen: Dictionary = {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Applies the stance part of a policy whenever an arrow is telegraphing.
func _apply_stance(state: Dictionary, policy: int) -> Dictionary:
	if not state["incoming"] or state["stance"] != Rules.STANCE_NONE:
		return state
	if policy == POLICY_ABSORB:
		return Rules.absorb(state)["state"]
	if policy == POLICY_DODGE:
		return Rules.dodge(state)["state"]
	return state


## A deliberate tapper: at most one dissolve per cooldown, always the nearest arrow.
func _play(seed_value: int, pace: String, policy: int, cooldown: float) -> Dictionary:
	var state: Dictionary = Rules.new_run(seed_value, pace)
	var last_tap: float = -1000.0
	while Rules.is_playing(state) and float(state["time"]) < TIME_LIMIT:
		state = _apply_stance(state, policy)
		var now: float = float(state["time"])
		if policy != POLICY_NOTHING and now - last_tap >= cooldown:
			var id: int = Rules.nearest_arrow_id(state)
			if id >= 0:
				var result: Dictionary = Rules.dissolve(state, id)
				if result["ok"]:
					state = result["state"]
					last_tap = now
		state = Rules.step(state, TICK)["state"]
	return state


## Advances without any tapping, applying only the stance policy.
func _advance_to(state: Dictionary, policy: int, until: float) -> Dictionary:
	while Rules.is_playing(state) and float(state["time"]) < until:
		state = _apply_stance(state, policy)
		state = Rules.step(state, TICK)["state"]
	return state


func _advance_until_landed(state: Dictionary, policy: int, count: int, limit: float) -> Dictionary:
	while Rules.is_playing(state) and int(state["landed"]) < count and float(state["time"]) < limit:
		state = _apply_stance(state, policy)
		state = Rules.step(state, TICK)["state"]
	return state


func _events_of(state: Dictionary, kind: String) -> Array:
	var found: Array = []
	for event in state["events"]:
		if event["kind"] == kind:
			found.append(event)
	return found


func _dues(state: Dictionary) -> Array:
	var dues: Array = []
	for event in _events_of(state, "telegraph"):
		dues.append(float(event["due"]))
	return dues


func _spawns_per_landing(state: Dictionary) -> float:
	var lands: Array = _events_of(state, "land")
	if lands.is_empty():
		return 0.0
	var total: int = 0
	for event in lands:
		total += int(event["spawns"])
	return float(total) / lands.size()


func _median(sorted_values: Array) -> float:
	var n: int = sorted_values.size()
	var mid: int = int(n / 2.0)
	if n % 2 == 1:
		return float(sorted_values[mid])
	return (float(sorted_values[mid - 1]) + float(sorted_values[mid])) * 0.5


func _check_counter_intuitive_rule() -> void:
	for seed_value in SEEDS:
		var absorbing: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
		var dodging: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_DODGE, NORMAL_COOLDOWN)
		var nothing: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_NOTHING, NORMAL_COOLDOWN)
		expect(Rules.is_won(absorbing), "absorb and dissolve wins normal seed %d" % seed_value)
		expect(Rules.is_lost(dodging), "dodge every time loses normal seed %d" % seed_value)
		expect(float(dodging["time"]) < float(absorbing["time"]) or Rules.is_lost(dodging),
			"dodging ends the run sooner or ends it lost, seed %d" % seed_value)
		expect(_spawns_per_landing(dodging) >= 2.0 * _spawns_per_landing(absorbing),
			"dodging spawns far more second arrows per landing, seed %d" % seed_value)
		expect(Rules.is_lost(nothing), "doing nothing also loses normal seed %d" % seed_value)


func _check_slow_pace_is_deliberate() -> void:
	for seed_value in fair_seeds:
		var absorbing: Dictionary = _play(seed_value, Rules.PACE_SLOW, POLICY_ABSORB, SLOW_COOLDOWN)
		expect(Rules.is_won(absorbing), "slow pace wins with one deliberate tap every 2 s, seed %d" % seed_value)
		if Rules.is_won(absorbing):
			slow_wins.append({"time": float(absorbing["time"]), "dissolved": int(absorbing["stats"]["dissolved"])})
		slow_absorb_runs.append(absorbing)
		var dodging: Dictionary = _play(seed_value, Rules.PACE_SLOW, POLICY_DODGE, SLOW_COOLDOWN)
		expect(Rules.is_lost(dodging), "slow pace still punishes dodging, seed %d" % seed_value)
	expect(Rules.pace_speed(Rules.PACE_SLOW) < Rules.pace_speed(Rules.PACE_NORMAL),
		"slow pace moves second arrows more slowly")
	expect(Rules.pace_interval_min(Rules.PACE_SLOW) > Rules.pace_interval_min(Rules.PACE_NORMAL),
		"slow pace spaces waves further apart")
	expect(Rules.pace_interval_max(Rules.PACE_SLOW) > Rules.pace_interval_max(Rules.PACE_NORMAL),
		"slow pace lengthens the longest lull")


func _check_first_arrows_always_land() -> void:
	for policy in [POLICY_NOTHING, POLICY_ABSORB, POLICY_DODGE]:
		var state: Dictionary = Rules.new_run(7, Rules.PACE_NORMAL)
		state = _advance_to(state, policy, 4.25)
		expect(int(state["landed"]) == 1, "first arrow lands under policy %d" % policy)
		if policy != POLICY_DODGE:
			state = _advance_until_landed(state, policy, 2, 30.0)
			expect(int(state["landed"]) == 2, "second wave lands under policy %d" % policy)
	var idle: Dictionary = _advance_to(Rules.new_run(7, Rules.PACE_NORMAL), POLICY_NOTHING, 4.25)
	var absorbing: Dictionary = _advance_to(Rules.new_run(7, Rules.PACE_NORMAL), POLICY_ABSORB, 4.25)
	expect(is_equal_approx(float(idle["incoming_at"]), float(absorbing["incoming_at"])),
		"stance does not move the landing time")


## The First Arrow timetable must not depend on what the player does: the due
## times and landing times under each policy agree on every shared wave.
func _check_schedule_ignores_action() -> void:
	for seed_value in fair_seeds:
		var runs: Dictionary = {}
		for policy in [POLICY_NOTHING, POLICY_ABSORB, POLICY_DODGE]:
			runs[policy] = _advance_to(Rules.new_run(seed_value, Rules.PACE_NORMAL), policy, SCHEDULE_HORIZON)
		var reference: Array = _dues(runs[POLICY_NOTHING])
		for policy in [POLICY_ABSORB, POLICY_DODGE]:
			var other: Array = _dues(runs[policy])
			var shared: int = mini(reference.size(), other.size())
			var same: bool = true
			for i in range(shared):
				same = same and absf(float(reference[i]) - float(other[i])) < TOLERANCE
			expect(same and shared >= 1, "schedule matches across policies, seed %d policy %d" % [seed_value, policy])
		for policy in runs.keys():
			var state: Dictionary = runs[policy]
			var telegraphs: Array = _events_of(state, "telegraph")
			var lands: Array = _events_of(state, "land")
			expect(lands.size() >= 1, "a first arrow lands under policy %d, seed %d" % [policy, seed_value])
			for i in range(lands.size()):
				var lead: float = float(lands[i]["t"]) - float(telegraphs[i]["t"])
				expect(absf(lead - Rules.pace_lead(Rules.PACE_NORMAL)) < TAP_TOLERANCE,
					"each telegraph lands after its lead, seed %d" % seed_value)


func _check_spawn_counts_by_stance() -> void:
	var absorbed: Dictionary = Rules.absorb(Rules.new_run(7, Rules.PACE_NORMAL))
	expect(not absorbed["ok"], "absorb before any arrow is telegraphing is refused")
	var fresh: Dictionary = Rules.new_run(7, Rules.PACE_NORMAL)
	var waiting: Dictionary = _advance_to(fresh, POLICY_NOTHING, 2.25)
	expect(waiting["incoming"], "first arrow telegraphs at two seconds")
	var with_absorb: Dictionary = Rules.absorb(waiting)["state"]
	var with_dodge: Dictionary = Rules.dodge(waiting)["state"]
	var absorb_landed: Dictionary = Rules.step(with_absorb, 2.0)["state"]
	var dodge_landed: Dictionary = Rules.step(with_dodge, 2.0)["state"]
	var nothing_landed: Dictionary = Rules.step(waiting, 2.0)["state"]
	var absorb_bounds: Vector2i = Rules.landing_bounds(Rules.STANCE_ABSORB)
	var untouched_bounds: Vector2i = Rules.landing_bounds(Rules.STANCE_NONE)
	var dodge_bounds: Vector2i = Rules.landing_bounds(Rules.STANCE_DODGE)
	var absorb_spawned: int = int(absorb_landed["stats"]["spawned"])
	var nothing_spawned: int = int(nothing_landed["stats"]["spawned"])
	var dodge_spawned: int = int(dodge_landed["stats"]["spawned"])
	expect(absorb_spawned >= absorb_bounds.x and absorb_spawned <= absorb_bounds.y,
		"absorb spawns one or two second arrows")
	expect(nothing_spawned >= untouched_bounds.x and nothing_spawned <= untouched_bounds.y,
		"untouched spawns two or three")
	expect(dodge_spawned >= dodge_bounds.x and dodge_spawned <= dodge_bounds.y,
		"dodge spawns four to six, more than absorb")
	expect(dodge_spawned > absorb_spawned, "dodge spawns more than absorb on the same seed")
	expect(absf(float(absorb_landed["steadiness"]) - (Rules.STEADINESS_MAX - Rules.FIRST_PAIN)) < 0.001,
		"absorbed landing costs the fixed first pain")
	var hot_ok: bool = true
	for arrow in dodge_landed["arrows"]:
		hot_ok = hot_ok and Rules.is_hot(arrow) \
			and float(arrow["speed"]) >= Rules.HOT_SPEED_MIN and float(arrow["speed"]) <= Rules.HOT_SPEED_MAX
	expect(hot_ok and not (dodge_landed["arrows"] as Array).is_empty(), "dodged arrows drift at hot speed")
	var plain_ok: bool = true
	for arrow in absorb_landed["arrows"]:
		plain_ok = plain_ok and not Rules.is_hot(arrow) \
			and float(arrow["speed"]) >= Rules.SPEED_MIN and float(arrow["speed"]) <= Rules.SPEED_MAX
	expect(plain_ok, "absorbed arrows drift at normal speed within bounds")


func _check_hits_and_spiral() -> void:
	var state: Dictionary = _advance_to(Rules.new_run(7, Rules.PACE_NORMAL), POLICY_NOTHING, 12.25)
	var reached: int = int(state["stats"]["reached"])
	expect(reached >= 1, "an untouched second arrow reaches the centre")
	var landing_offers: int = 0
	for event in _events_of(state, "land"):
		landing_offers += int(event["spawns"])
	var offered: int = int(state["stats"]["spawned"]) + int(state["stats"]["dropped"])
	expect(offered == landing_offers + Rules.HIT_SPAWNS * reached,
		"landings and arrivals at the centre account for every spawn (spiral bookkeeping)")
	expect(_events_of(state, "reach").size() == reached, "each arrival at the centre is in the trace")
	expect(state["steadiness"] < Rules.STEADINESS_MAX - Rules.FIRST_PAIN * int(state["landed"]),
		"arrivals at the centre cost steadiness")


func _check_determinism() -> void:
	for seed_value in [5, 99]:
		var first: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
		var second: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
		expect(first == second, "same seed and calls give identical state, seed %d" % seed_value)
		expect(not (first["events"] as Array).is_empty() and first["events"] == second["events"],
			"same seed and calls give the identical event trace, seed %d" % seed_value)
	var first_run: Dictionary = _play(5, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
	var other_seed: Dictionary = _play(6, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
	expect(first_run["events"] != other_seed["events"], "a different seed gives a different trace")
	var a: Dictionary = _advance_to(Rules.new_run(7, Rules.PACE_NORMAL), POLICY_NOTHING, 4.25)
	var b: Dictionary = _advance_to(Rules.new_run(8, Rules.PACE_NORMAL), POLICY_NOTHING, 4.25)
	expect(float(a["arrows"][0]["base"]) != float(b["arrows"][0]["base"]),
		"different seeds place second arrows differently")


func _check_invalid_input_is_inert() -> void:
	var state: Dictionary = Rules.new_run(3, Rules.PACE_NORMAL)
	var before: Dictionary = state.duplicate(true)
	var refused_absorb: Dictionary = Rules.absorb(state)
	expect(not refused_absorb["ok"] and refused_absorb["state"] == before, "absorb with nothing incoming is inert")
	var refused_dodge: Dictionary = Rules.dodge(state)
	expect(not refused_dodge["ok"] and refused_dodge["state"] == before, "dodge with nothing incoming is inert")
	var refused_dissolve: Dictionary = Rules.dissolve(state, 999)
	expect(not refused_dissolve["ok"] and refused_dissolve["state"] == before, "unknown arrow id is inert")
	expect(not Rules.step(state, -0.5)["ok"], "negative dt is refused")
	expect(not Rules.step(state, NAN)["ok"], "NaN dt is refused")
	var zero: Dictionary = Rules.step(state, 0.0)
	expect(zero["ok"] and zero["state"] == before, "zero dt changes nothing")
	expect(state == before, "input dictionary is never mutated")

	var telegraphing: Dictionary = _advance_to(Rules.new_run(3, Rules.PACE_NORMAL), POLICY_NOTHING, 2.25)
	var absorbed: Dictionary = Rules.absorb(telegraphing)["state"]
	var second_try: Dictionary = Rules.dodge(absorbed)
	expect(not second_try["ok"] and second_try["state"]["stance"] == Rules.STANCE_ABSORB,
		"a stance cannot be changed once chosen")
	expect(not Rules.absorb(absorbed)["ok"], "absorb cannot be repeated for the same arrow")


func _check_terminal_states() -> void:
	var lost: Dictionary = _play(11, Rules.PACE_NORMAL, POLICY_NOTHING, NORMAL_COOLDOWN)
	expect(Rules.is_lost(lost) and float(lost["steadiness"]) == 0.0, "steadiness at zero ends the run")
	expect(not Rules.step(lost, 0.1)["ok"], "a lost run does not advance")
	var some_id: int = Rules.nearest_arrow_id(lost)
	expect(not Rules.dissolve(lost, some_id)["ok"] and not Rules.absorb(lost)["ok"],
		"a lost run accepts no actions")

	var won: Dictionary = _play(11, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
	expect(int(won["landed"]) == Rules.WAVES and (won["arrows"] as Array).is_empty(),
		"a win means every wave landed and the ridge is clear")


func _check_dissolve_and_helpers() -> void:
	var empty: Dictionary = Rules.new_run(4, Rules.PACE_NORMAL)
	expect(Rules.nearest_arrow_id(empty) == -1, "no nearest arrow when none are active")
	var busy: Dictionary = _advance_to(Rules.new_run(4, Rules.PACE_NORMAL), POLICY_NOTHING, 4.25)
	var id: int = Rules.nearest_arrow_id(busy)
	var cleared: Dictionary = Rules.dissolve(busy, id)
	expect(cleared["ok"] and (cleared["state"]["arrows"] as Array).size() == (busy["arrows"] as Array).size() - 1,
		"dissolve removes exactly one arrow")
	expect(int(cleared["state"]["stats"]["dissolved"]) == 1, "dissolve is counted")
	expect(Rules.first_label(99) == "Injury" and Rules.second_label(-3) == "Panic",
		"labels clamp to valid indexes")
	expect(Rules.valid_pace("slow") and Rules.valid_pace("normal") and not Rules.valid_pace("turbo"),
		"only slow and normal are valid paces")
	expect(Rules.new_run(4, "turbo")["pace"] == Rules.PACE_NORMAL, "invalid pace falls back to normal")
	expect(Rules.seconds_until_landing(busy) >= 0.0, "time to landing is never negative")


func _check_bounds_throughout() -> void:
	var state: Dictionary = Rules.new_run(21, Rules.PACE_NORMAL)
	var bounded: bool = true
	var guard: int = 0
	while Rules.is_playing(state) and guard < 2000:
		guard += 1
		state = _apply_stance(state, POLICY_DODGE)
		var steadiness: float = float(state["steadiness"])
		bounded = bounded and steadiness >= 0.0 and steadiness <= Rules.STEADINESS_MAX
		state = Rules.step(state, TICK)["state"]
	expect(bounded, "steadiness stays between zero and its maximum")


## Walks one run's trace: gaps, landing counts, speeds, shape and per-wave labels.
func _check_trace_bounds(state: Dictionary, pace: String) -> void:
	var seed_value: int = int(state["seed"])
	var previous_due: float = -1.0
	var telegraphs: int = 0
	var wave_labels: Dictionary = {}
	for event in state["events"]:
		match event["kind"]:
			"telegraph":
				var due: float = float(event["due"])
				if telegraphs == 0:
					expect(absf(due - Rules.FIRST_DELAY) < TOLERANCE, "first arrow is due at two seconds, seed %d" % seed_value)
				else:
					var gap: float = due - previous_due
					expect(gap >= Rules.pace_interval_min(pace) - TOLERANCE \
						and gap <= Rules.pace_interval_max(pace) + TOLERANCE,
						"wave gap %.2f in bounds, seed %d %s" % [gap, seed_value, pace])
					expect(gap > Rules.pace_lead(pace), "waves never overlap, seed %d" % seed_value)
					if pace == Rules.PACE_NORMAL:
						close_gaps += int(gap < Rules.STEADY_INTERVAL_MIN)
						lull_gaps += int(gap > Rules.STEADY_INTERVAL_MAX)
				previous_due = due
				telegraphs += 1
			"land":
				wave_labels = {}
				var bounds: Vector2i = Rules.landing_bounds(event["stance"])
				var spawns: int = int(event["spawns"])
				expect(spawns >= bounds.x and spawns <= bounds.y,
					"landing spawns %d within %s, seed %d" % [spawns, str(bounds), seed_value])
			"spawn":
				_check_spawn_event(event, seed_value)
				wave_labels[int(event["label"])] = true
				expect(wave_labels.size() <= Rules.WAVE_LABEL_POOL,
					"a wave uses at most %d labels, seed %d" % [Rules.WAVE_LABEL_POOL, seed_value])


func _check_spawn_event(event: Dictionary, seed_value: int) -> void:
	var speed: float = float(event["speed"])
	if bool(event["hot"]):
		expect(speed >= Rules.HOT_SPEED_MIN - TOLERANCE and speed <= Rules.HOT_SPEED_MAX + TOLERANCE,
			"hot second arrow speed in bounds, seed %d" % seed_value)
	else:
		expect(speed >= Rules.SPEED_MIN - TOLERANCE and speed <= Rules.SPEED_MAX + TOLERANCE,
			"second arrow speed in bounds, seed %d" % seed_value)
	var base: float = float(event["base"])
	expect(base >= 0.0 and base < TAU, "approach angle in [0, TAU), seed %d" % seed_value)
	var curve: float = float(event["curve"])
	var wob: float = float(event["wob"])
	expect(absf(curve) <= Rules.CURVE_MAX + TOLERANCE, "curve within bounds, seed %d" % seed_value)
	expect(wob >= 0.0 and wob <= Rules.WOBBLE_MAX + TOLERANCE, "wobble within bounds, seed %d" % seed_value)
	var label: int = int(event["label"])
	expect(label >= 0 and label < Rules.SECOND_LABELS.size(), "label index in the pool, seed %d" % seed_value)
	labels_seen[label] = true
	curved_arrows += int(absf(curve) > 0.0)
	wobbling_arrows += int(wob > 0.0)


func _check_schedule_bounds_and_variety() -> void:
	for seed_value in fair_seeds:
		var normal: Dictionary = _play(seed_value, Rules.PACE_NORMAL, POLICY_ABSORB, NORMAL_COOLDOWN)
		normal_absorb_runs.append(normal)
	for state in slow_absorb_runs:
		_check_trace_bounds(state, Rules.PACE_SLOW)
	for state in normal_absorb_runs:
		_check_trace_bounds(state, Rules.PACE_NORMAL)
	var dodge_state: Dictionary = _play(fair_seeds[0], Rules.PACE_NORMAL, POLICY_DODGE, NORMAL_COOLDOWN)
	_check_trace_bounds(dodge_state, Rules.PACE_NORMAL)
	expect(close_gaps >= 1, "some seeds bring two first arrows close together")
	expect(lull_gaps >= 1, "some seeds bring a long lull between first arrows")
	expect(curved_arrows >= 1 and wobbling_arrows >= 1, "some second arrows curve and some wobble")
	expect(labels_seen.size() > 4, "labels come from a pool larger than the original four (saw %d)" % labels_seen.size())


## Outcome measures for absorb-and-dissolve over the fair seeds. Final steadiness
## is not used: a won run always ends at 19 (the last landing costs one and the
## ridge clears before any regeneration), and the lowest steadiness is 19 on Slow
## for the same reason, so neither tells seeds apart. Time to win and the number
## of Second Arrows dissolved do.
func _won_run(steadiness: float) -> Dictionary:
	var run: Dictionary = Rules.new_run(FIRST_SEED, Rules.PACE_NORMAL)
	run["status"] = Rules.STATUS_WON
	run["steadiness"] = steadiness
	return run


## Win tiers: 0 unless won; 3 at 85% of steadiness or more, 2 at 50% or more, else 1.
func _check_win_tier() -> void:
	expect(Rules.win_tier(Rules.new_run(FIRST_SEED, Rules.PACE_NORMAL)) == 0, "a run in progress has win tier 0")
	var lost: Dictionary = Rules.new_run(FIRST_SEED, Rules.PACE_NORMAL)
	lost["status"] = Rules.STATUS_LOST
	lost["steadiness"] = 0.0
	expect(Rules.win_tier(lost) == 0, "a lost run has win tier 0")
	expect(Rules.win_tier({}) == 0, "an empty dictionary has win tier 0")
	var cases: Array = [
		[Rules.STEADINESS_MAX, 3], [17.0, 3], [16.99, 2], [10.0, 2], [9.99, 1], [0.5, 1], [0.0, 1],
	]
	for case in cases:
		var steadiness: float = case[0]
		var expected: int = case[1]
		expect(Rules.win_tier(_won_run(steadiness)) == expected,
			"a win at steadiness %.2f gives tier %d (got %d)" % [steadiness, expected, Rules.win_tier(_won_run(steadiness))])
	expect(Rules.win_tier(_won_run(50.0)) == 3, "steadiness above the maximum still reads as tier 3")


func _check_outcomes_vary_by_seed() -> void:
	var times: Dictionary = {}
	var dissolved: Dictionary = {}
	var time_values: Array = []
	var dissolved_values: Array = []
	for entry in slow_wins:
		times[snappedf(float(entry["time"]), 0.01)] = true
		dissolved[int(entry["dissolved"])] = true
		time_values.append(float(entry["time"]))
		dissolved_values.append(float(entry["dissolved"]))
	expect(times.size() >= DISTINCT_OUTCOMES,
		"seeds change the time to win: at least %d distinct values (saw %d)" % [DISTINCT_OUTCOMES, times.size()])
	expect(dissolved.size() >= DISTINCT_OUTCOMES,
		"seeds change how many second arrows are dissolved: at least %d distinct counts (saw %d)" % [DISTINCT_OUTCOMES, dissolved.size()])
	time_values.sort()
	dissolved_values.sort()
	if not time_values.is_empty():
		print("Slow absorb-and-dissolve, %d seeds won: time to win min %.2f s, median %.2f s, max %.2f s; %d distinct" % [
			time_values.size(), float(time_values[0]), _median(time_values),
			float(time_values[time_values.size() - 1]), times.size()])
		print("Slow absorb-and-dissolve, second arrows dissolved: min %d, median %.1f, max %d; %d distinct" % [
			int(dissolved_values[0]), _median(dissolved_values), int(dissolved_values[dissolved_values.size() - 1]), dissolved.size()])
	var normal_low: Array = []
	for state in normal_absorb_runs:
		if Rules.is_won(state):
			normal_low.append(float(state["stats"]["low"]))
	normal_low.sort()
	if not normal_low.is_empty():
		print("Normal absorb-and-dissolve lowest steadiness over %d seeds: min %.2f, median %.2f, max %.2f" % [
			normal_low.size(), float(normal_low[0]), _median(normal_low), float(normal_low[normal_low.size() - 1])])


func _initialize() -> void:
	for i in range(FAIR_SEED_COUNT):
		fair_seeds.append(FIRST_SEED + i * SEED_STEP)
	_check_counter_intuitive_rule()
	_check_slow_pace_is_deliberate()
	_check_first_arrows_always_land()
	_check_schedule_ignores_action()
	_check_spawn_counts_by_stance()
	_check_hits_and_spiral()
	_check_determinism()
	_check_invalid_input_is_inert()
	_check_terminal_states()
	_check_dissolve_and_helpers()
	_check_bounds_throughout()
	_check_schedule_bounds_and_variety()
	_check_outcomes_vary_by_seed()
	_check_win_tier()
	print("The Second Arrow rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
