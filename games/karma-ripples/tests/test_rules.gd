extends SceneTree
## Ripples rules: meltdown, untangling, partial help, single intention,
## determinism, invalid input, and grid invariants.

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Grid = preload("res://scripts/karma_grid.gd")
const Placements = preload("res://scripts/karma_placements.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _snapshot(state: Dictionary) -> String:
	return JSON.stringify(state)


func _initialize() -> void:
	_check_scenarios()
	_check_placement_targets()
	_check_meltdown_and_solutions()
	_check_partial_help()
	_check_timing_and_letting_go()
	_check_single_intention_and_invalid_input()
	_check_determinism()
	_check_stepping_and_invariants()
	_check_chain_and_events()
	print("Ripples rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_scenarios() -> void:
	expect(Scenes.COUNT == 3, "three handmade scenarios")
	expect(Rules.new_scenario(-1).is_empty(), "negative scenario index returns empty state")
	expect(Rules.new_scenario(Scenes.COUNT).is_empty(), "out-of-range scenario index returns empty state")
	expect(Rules.LOOP_TICKS * Rules.TICK_SECONDS == 60.0, "loop lasts exactly 60 seconds")
	expect(Rules.KINDS.size() == 4, "four intention kinds")
	for index in range(Scenes.COUNT):
		var state: Dictionary = Rules.new_scenario(index)
		expect(state["villagers"].size() == 8, "scene %d has eight villagers" % index)
		var ids: Dictionary = {}
		for p in state["villagers"]:
			ids[p["id"]] = true
		expect(ids.size() == 8, "scene %d villager ids are unique" % index)
		expect(int(state["tick"]) == 0 and not bool(state["finished"]), "scene %d starts at tick 0" % index)
		expect((state["intention"] as Dictionary).is_empty(), "scene %d starts with no intention" % index)


## Enumerates every legal placement (8 villagers x 4 kinds x 120 ticks) for each
## scene once, then checks the difficulty targets in DESIGN.md and README.md.
func _check_placement_targets() -> void:
	for index in range(Scenes.COUNT):
		var result: Dictionary = Placements.enumerate(index, 1)
		var counts: Dictionary = result["counts"]
		var total: int = (result["placements"] as Array).size()
		expect(total == 8 * Rules.KINDS.size() * Rules.LOOP_TICKS,
			"scene %d enumerates every villager x kind x tick" % index)
		expect(int(result["baseline"]) >= 3, "scene %d with no intention still ends in meltdown" % index)
		expect(int(counts["full"]) >= 1, "scene %d has at least one full solution" % index)
		expect(float(counts["full"]) / total < 0.10,
			"scene %d full solutions are under 10%% of placements (got %d of %d)" % [index, counts["full"], total])
		var partial_villagers: Dictionary = {}
		var partial_count: int = 0
		for p in result["placements"]:
			if p["outcome"] == Placements.PARTIAL:
				partial_count += 1
				partial_villagers[p["villager"]] = true
		expect(partial_count >= 6, "scene %d has at least six partial placements (got %d)" % [index, partial_count])
		expect(partial_villagers.size() >= 3,
			"scene %d partial placements span at least three villagers (got %d)" % [index, partial_villagers.size()])
		var sol: Dictionary = Scenes.scene(index)["solution"]
		var known: bool = false
		for p in result["placements"]:
			if p["villager"] == sol["villager"] and p["kind"] == sol["kind"] and int(p["tick"]) == int(sol["tick"]):
				known = p["outcome"] == Placements.FULL
		expect(known, "scene %d known solution is classed as full" % index)
	# The enumeration reads the base state only and must not change it.
	var base: Dictionary = Rules.new_scenario(1)
	var before: String = _snapshot(base)
	Placements.enumerate_state(base, 16)
	expect(_snapshot(base) == before, "enumeration does not mutate the base state")

func _check_meltdown_and_solutions() -> void:
	for index in range(Scenes.COUNT):
		var base: Dictionary = Rules.new_scenario(index)
		var melt: Dictionary = Rules.run(base)
		expect(Rules.upset_count(melt) >= 3, "scene %d with no intention melts down" % index)
		var solution: Dictionary = Scenes.scene(index)["solution"]
		var placed: Dictionary = Rules.place_intention(base, solution["villager"], solution["kind"], int(solution["tick"]))
		expect(bool(placed["ok"]), "scene %d known solution is accepted" % index)
		var final: Dictionary = Rules.run(placed["state"])
		expect(Rules.upset_count(final) == 0, "scene %d known solution leaves 0 upset" % index)


func _check_partial_help() -> void:
	var examples: Array = [
		[0, "mara", "offer_help", 20],
		[1, "ilse", "hold_door", 0],
		[2, "tobin", "patience", 4],
	]
	for example in examples:
		var base: Dictionary = Rules.new_scenario(int(example[0]))
		var melt_count: int = Rules.upset_count(Rules.run(base))
		var placed: Dictionary = Rules.place_intention(base, example[1], example[2], int(example[3]))
		var partial: int = Rules.upset_count(Rules.run(placed["state"]))
		expect(partial > 0 and partial < melt_count,
			"scene %d wrong placement (%s %s) only partly helps" % [example[0], example[1], example[2]])


func _check_timing_and_letting_go() -> void:
	var base: Dictionary = Rules.new_scenario(0)
	var early: Dictionary = Rules.place_intention(base, "tobin", "hold_insult", 2)
	var late: Dictionary = Rules.place_intention(base, "tobin", "hold_insult", 40)
	expect(Rules.upset_count(Rules.run(early["state"])) == 0, "letting go early (hold back insult at 1 s) untangles")
	expect(Rules.upset_count(Rules.run(late["state"])) > 0, "the same letting go at 20 s comes too late")
	var melt: Dictionary = Rules.run(base)
	expect(_count_kind(melt, "snap") > 0, "fighting back (snapping) drives the meltdown")
	expect(_count_kind(Rules.run(early["state"]), "snap") < _count_kind(melt, "snap"),
		"holding back the insult cuts the number of snaps")


func _check_single_intention_and_invalid_input() -> void:
	var base: Dictionary = Rules.new_scenario(0)
	var first: Dictionary = Rules.place_intention(base, "tobin", "hold_door", 2)
	expect(bool(first["ok"]), "first intention accepted")
	var before: String = _snapshot(first["state"])
	var second: Dictionary = Rules.place_intention(first["state"], "ilse", "patience", 5)
	expect(not bool(second["ok"]) and String(second["error"]) != "", "second intention rejected")
	expect(_snapshot(second["state"]) == before, "rejected second intention leaves state unchanged")

	var untouched: String = _snapshot(base)
	var nobody: Dictionary = Rules.place_intention(base, "nobody", "patience", 0)
	expect(not bool(nobody["ok"]), "unknown villager rejected")
	expect(_snapshot(base) == untouched, "unknown villager leaves state unchanged")
	for bad_tick in [-1, 120, 999]:
		var result: Dictionary = Rules.place_intention(base, "mara", "patience", bad_tick)
		expect(not bool(result["ok"]), "tick %d outside the loop rejected" % bad_tick)
	expect(_snapshot(base) == untouched, "invalid ticks leave state unchanged")
	var bad_kind: Dictionary = Rules.place_intention(base, "mara", "shout", 0)
	expect(not bool(bad_kind["ok"]), "unknown intention kind rejected")
	expect(_snapshot(base) == untouched, "unknown kind leaves state unchanged")

	var started: Dictionary = Rules.step(Rules.new_scenario(1))
	var late: Dictionary = Rules.place_intention(started, "mara", "patience", 3)
	expect(not bool(late["ok"]), "intention cannot be placed after the loop starts")
	var empty: Dictionary = Rules.place_intention({}, "mara", "patience", 0)
	expect(not bool(empty["ok"]) and (empty["state"] as Dictionary).is_empty(), "no scenario, no intention")


func _check_determinism() -> void:
	var a: Dictionary = Rules.run(Rules.new_scenario(0))
	var b: Dictionary = Rules.run(Rules.new_scenario(0))
	expect(JSON.stringify(Rules.event_log(a)) == JSON.stringify(Rules.event_log(b)),
		"same scenario gives identical event logs twice")
	var placed: Dictionary = Rules.place_intention(Rules.new_scenario(2), "ilse", "hold_door", 4)
	var c: Dictionary = Rules.run(placed["state"])
	var d: Dictionary = Rules.run(placed["state"])
	expect(JSON.stringify(Rules.event_log(c)) == JSON.stringify(Rules.event_log(d)),
		"same intention gives identical event logs twice")
	expect(_snapshot(c) == _snapshot(d), "same intention gives identical final state")


func _check_stepping_and_invariants() -> void:
	var state: Dictionary = Rules.new_scenario(0)
	var before: String = _snapshot(state)
	var next: Dictionary = Rules.step(state)
	expect(int(next["tick"]) == 1, "one step advances one tick")
	expect(_snapshot(state) == before, "step does not mutate its input")
	var current: Dictionary = state
	var invariant_ok: bool = true
	for i in range(Rules.LOOP_TICKS):
		current = Rules.step(current)
		var seen: Dictionary = {}
		for p in current["villagers"]:
			var c: Vector2i = Grid.cell_of(p)
			var inside: bool = c.x >= 0 and c.y >= 0 and c.x < Grid.SIZE and c.y < Grid.SIZE
			if not inside or Grid.is_wall(current, c) or seen.has(c):
				invariant_ok = false
			seen[c] = true
			if int(p["tension"]) < 0 or int(p["tension"]) > Rules.TENSION_MAX:
				invariant_ok = false
	expect(invariant_ok, "every tick keeps villagers on free, unique cells and tension in range")
	expect(bool(current["finished"]) and int(current["tick"]) == Rules.LOOP_TICKS, "loop finishes at tick 120")
	expect(_snapshot(Rules.step(current)) == _snapshot(current), "stepping a finished loop changes nothing")
	expect(Rules.index_of(state, "nobody") == -1, "index_of returns -1 for unknown ids")
	expect(Rules.mood_of(state, 99) == Rules.MOOD_CALM, "mood_of out of range is calm")


func _check_chain_and_events() -> void:
	var melt: Dictionary = Rules.run(Rules.new_scenario(0))
	var events: Array = Rules.event_log(melt)
	var ids_match: bool = true
	for i in range(events.size()):
		if int(events[i]["id"]) != i or int(events[i]["cause"]) >= i:
			ids_match = false
	expect(ids_match, "event ids match their positions and causes point backwards")
	expect(_count_kind(melt, "bump") > 0 and _count_kind(melt, "dropped") > 0,
		"meltdown includes the bump and dropped letters")
	expect(Rules.chain_lines(melt).size() > 0, "meltdown has a cause-to-effect chain")

	var placed: Dictionary = Rules.place_intention(Rules.new_scenario(0), "tobin", "hold_insult", 2)
	var fin: Dictionary = Rules.run(placed["state"])
	var held_from_intention: bool = false
	for e in Rules.event_log(fin):
		if e["kind"] == "held" and int(e["cause"]) == Rules.INTENTION_EVENT:
			held_from_intention = true
	expect(held_from_intention, "held insult is traced back to the intention event")
	expect(Rules.upset_count(fin) == 0, "solution has no upset villagers at the end")

	var help: Dictionary = Rules.place_intention(Rules.new_scenario(0), "juno", "offer_help", 0)
	var help_final: Dictionary = Rules.run(help["state"])
	expect(_count_kind(help_final, "help_none") == 1, "offer help with nobody nearby says so")


func _count_kind(state: Dictionary, kind: String) -> int:
	var count: int = 0
	for e in Rules.event_log(state):
		if e["kind"] == kind:
			count += 1
	return count
