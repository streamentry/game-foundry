extends SceneTree
## Seeded random-action stress test for Stillness Detective (checklist G4/P1).
## Every case on every pace gets fixed-seed runs of random actions: single steps
## with random input, still and hold bursts, note closes, answers and pace
## switches. After every action the rules must keep their promises: clues only
## grow, ids are known and unique, progress stays in range, solved is sticky and
## means complete. Saves must round trip, and the same seed must give the same
## result.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const Progress = preload("res://scripts/progress.gd")

const ACTIONS: int = 1000
const BASE_SEED: int = 20261210
const ROUND_TRIP_EVERY: int = 250
const OPTION_COUNT: int = 3
const PACE_NAMES: Array = ["standard", "gentle"]

var checks: int = 0
var failures: int = 0
var clues_found_total: int = 0
var runs_with_clue: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	var run_index: int = 0
	var run_count: int = 0
	for case_id in Library.ids():
		for pace in PACE_NAMES:
			var seed_value: int = BASE_SEED + run_index * 7919
			run_index += 1
			var label: String = "%s/%s seed %d" % [String(case_id), String(pace), seed_value]
			var first: Dictionary = run_case(String(case_id), String(pace), seed_value)
			var second: Dictionary = run_case(String(case_id), String(pace), seed_value)
			run_count += 2
			expect(String(first["problem"]) == "", "%s: %s" % [label, String(first["problem"])])
			expect(String(second["problem"]) == "", "%s (second run): %s" % [label, String(second["problem"])])
			expect(var_to_str(first["summary"]) == var_to_str(second["summary"]),
				"%s: the same seed gave different revealed clues or solved flags" % label)
			var found: int = (first["summary"]["revealed"] as Array).size()
			clues_found_total += found
			if found > 0:
				runs_with_clue += 1
	expect(runs_with_clue > 0, "at least one run across all cases found at least one clue")
	var seconds: float = float(Time.get_ticks_msec() - started) / 1000.0
	print("Stillness Detective monkey: %d runs, %d clues found in total, %.1f s" % [run_count, clues_found_total, seconds])
	print("Stillness Detective monkey: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## One seeded run of ACTIONS random actions. Returns the first broken promise
## ("problem", empty when none) and the final facts ("summary").
func run_case(case_id: String, pace: String, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spec: Dictionary = Library.get_case(case_id)
	var clue_ids: Array = []
	for raw in spec["clues"]:
		clue_ids.append(String((raw as Dictionary)["id"]))
	var targets: Dictionary = spec["targets"]
	var target_names: Array = targets.keys()
	var tracker: Dictionary = {"problem": "", "count": 0, "solved": false, "case_id": case_id, "clue_ids": clue_ids}
	var state: Dictionary = Rules.new_case(seed_value, pace, case_id)
	_observe(state, tracker)
	for n in range(ACTIONS):
		if String(tracker["problem"]) != "":
			break
		var roll: float = rng.randf()
		if roll < 0.30:
			state = _apply_step(state, rng.randf_range(0.01, 0.6), random_input(rng), tracker)
		elif roll < 0.50:
			state = _still_burst(state, rng, tracker)
		elif roll < 0.62:
			state = _target_burst(state, rng, targets, target_names, true, rng.randf() < 0.5, tracker)
		elif roll < 0.72:
			state = _target_burst(state, rng, targets, target_names, false, true, tracker)
		elif roll < 0.80:
			state = _take(Rules.close_note(state), state, tracker, false)
		elif roll < 0.90:
			state = _take(Rules.answer(state, rng.randi_range(0, OPTION_COUNT - 1)), state, tracker, false)
		else:
			var other: String = "gentle" if String(state["pace"]) == "standard" else "standard"
			state = _take(Rules.set_pace(state, other), state, tracker, true)
		if (n + 1) % ROUND_TRIP_EVERY == 0:
			_round_trip(state, tracker)
	_round_trip(state, tracker)
	var summary: Dictionary = {
		"revealed": Rules.revealed_clues(state),
		"solved": bool(state["solved"]),
		"seed": seed_value,
	}
	return {"problem": String(tracker["problem"]), "summary": summary}


## Random input over the whole room: touch, focus and eyes all random.
func random_input(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"touching": rng.randf() < 0.5,
		"focus": Vector2(rng.randf_range(0.0, Content.ROOM_SIZE.x), rng.randf_range(0.0, Content.ROOM_SIZE.y)),
		"eyes_closed": rng.randf() < 0.5,
	}


func still_input() -> Dictionary:
	return {"touching": false, "focus": Content.SETTLE_ANCHOR, "eyes_closed": false}


## Consecutive still steps, so settle clues can actually be found.
func _still_burst(state: Dictionary, rng: RandomNumberGenerator, tracker: Dictionary) -> Dictionary:
	var count: int = rng.randi_range(8, 20)
	for i in range(count):
		state = _apply_step(state, rng.randf_range(0.2, 0.6), still_input(), tracker)
	return state


## Holds or dims on one randomly chosen target, so watch, lean and dim clues can finish.
func _target_burst(state: Dictionary, rng: RandomNumberGenerator, targets: Dictionary, names: Array,
		touching: bool, eyes: bool, tracker: Dictionary) -> Dictionary:
	if names.is_empty():
		return state
	var name: String = String(names[rng.randi_range(0, names.size() - 1)])
	var at: Vector2 = (targets[name] as Dictionary)["at"]
	var input: Dictionary = {"touching": touching, "focus": at, "eyes_closed": eyes}
	var count: int = rng.randi_range(6, 14)
	for i in range(count):
		state = _apply_step(state, rng.randf_range(0.2, 0.6), input, tracker)
	return state


func _apply_step(state: Dictionary, dt: float, input: Dictionary, tracker: Dictionary) -> Dictionary:
	if String(tracker["problem"]) != "":
		return state
	var result: Dictionary = Rules.step(state, dt, input)
	if not bool(result["ok"]):
		tracker["problem"] = "step rejected valid input (dt %.3f)" % dt
		return state
	return _take(result, state, tracker, true)


## Takes the state from a rules result and checks it. A rejected result keeps the
## previous state. must_be_ok makes a rejected result a problem.
func _take(result: Dictionary, previous: Dictionary, tracker: Dictionary, must_be_ok: bool) -> Dictionary:
	if String(tracker["problem"]) != "":
		return previous
	if must_be_ok and not bool(result["ok"]):
		tracker["problem"] = "rules rejected a valid action"
		return previous
	var next: Dictionary = result["state"]
	_observe(next, tracker)
	return next


## Checks the promises that must hold after every action. Records the first problem.
func _observe(state: Dictionary, tracker: Dictionary) -> void:
	if String(tracker["problem"]) != "":
		return
	var clue_ids: Array = tracker["clue_ids"]
	var revealed: Array = Rules.revealed_clues(state)
	var seen: Dictionary = {}
	var problem: String = ""
	if not PACE_NAMES.has(String(state["pace"])):
		problem = "unknown pace %s" % String(state["pace"])
	for id in revealed:
		if problem != "":
			break
		if not clue_ids.has(id):
			problem = "revealed unknown clue %s" % String(id)
		elif seen.has(id):
			problem = "clue %s is revealed twice" % String(id)
		seen[id] = true
	if problem == "" and revealed.size() < int(tracker["count"]):
		problem = "revealed clues fell from %d to %d" % [int(tracker["count"]), revealed.size()]
	for id in clue_ids:
		if problem != "":
			break
		var ratio: float = Rules.progress_ratio(state, String(id))
		if ratio < 0.0 or ratio > 1.0:
			problem = "progress of %s is %.3f, outside [0, 1]" % [String(id), ratio]
	var active: String = Rules.active_clue(state)
	if problem == "" and active != "":
		var active_ratio: float = Rules.progress_ratio(state, active)
		if active_ratio < 0.0 or active_ratio > 1.0:
			problem = "active clue %s progress %.3f outside [0, 1]" % [active, active_ratio]
	if problem == "" and bool(tracker["solved"]) and not bool(state["solved"]):
		problem = "a solved case became unsolved"
	if problem == "" and bool(state["solved"]) and not Rules.is_complete(state):
		problem = "solved without every clue in the notebook"
	tracker["count"] = revealed.size()
	tracker["solved"] = bool(state["solved"])
	if problem != "":
		tracker["problem"] = problem


## Saves the state through JSON and back. The revealed list, solved flag and seed
## must survive both the document and the resume path.
func _round_trip(state: Dictionary, tracker: Dictionary) -> void:
	if String(tracker["problem"]) != "":
		return
	var case_id: String = String(tracker["case_id"])
	var doc: Dictionary = Progress.fresh()
	doc["pace"] = String(state["pace"])
	doc["cases"][case_id] = Progress.case_entry(state)
	var parsed: Variant = JSON.parse_string(JSON.stringify(doc))
	if typeof(parsed) != TYPE_DICTIONARY:
		tracker["problem"] = "the save did not parse back as a dictionary"
		return
	var loaded: Dictionary = Progress.validated(parsed)
	var entry: Dictionary = loaded["cases"][case_id]
	var revealed: Array = Rules.revealed_clues(state)
	if entry["revealed"] != revealed:
		tracker["problem"] = "saved revealed clues %s differ from %s" % [str(entry["revealed"]), str(revealed)]
		return
	if bool(entry["solved"]) != bool(state["solved"]):
		tracker["problem"] = "saved solved flag differs"
		return
	var resumed: Dictionary = Progress.restore_state(loaded, case_id)
	if Rules.revealed_clues(resumed) != revealed:
		tracker["problem"] = "resumed revealed clues differ from the live case"
	elif bool(resumed["solved"]) != bool(state["solved"]):
		tracker["problem"] = "resumed solved flag differs from the live case"
	elif int(resumed["seed"]) != int(state["seed"]):
		tracker["problem"] = "resumed seed differs from the live case"
