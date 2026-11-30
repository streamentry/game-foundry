extends SceneTree
## Ripples rules: handmade scenes, single intention, invalid input, determinism,
## stepping invariants, cause-to-effect chains, the blow-up twist on every scene,
## and the hidden-rule words kept out of the onboarding text.

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Grid = preload("res://scripts/karma_grid.gd")
const Analysis = preload("res://scripts/karma_analysis.gd")
const Copy = preload("res://scripts/copy.gd")
const Generator = preload("res://scripts/karma_generator.gd")
const Families = preload("res://scripts/karma_families.gd")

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
	_check_catalogue()
	_check_handmade_meltdown_and_solutions()
	_check_partial_help()
	_check_timing_and_letting_go()
	_check_single_intention_and_invalid_input()
	_check_determinism()
	_check_stepping_and_invariants()
	_check_chain_and_events()
	_check_twist_on_every_scene()
	_check_onboarding_hides_the_rule()
	_check_families()
	_check_held_insult_gives_no_calm()
	print("Ripples rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_catalogue() -> void:
	expect(Scenes.COUNT >= 60, "at least 60 scenes (got %d)" % Scenes.COUNT)
	expect(Scenes.HANDMADE == 3, "three handmade scenes are kept")
	expect(Rules.new_scenario(-1).is_empty(), "negative scene index returns empty state")
	expect(Rules.new_scenario(Scenes.COUNT).is_empty(), "out-of-range scene index returns empty state")
	expect(Rules.LOOP_TICKS * Rules.TICK_SECONDS == 60.0, "loop lasts exactly 60 seconds")
	expect(Rules.KINDS.size() == 4, "four intention kinds")
	for index in range(Scenes.COUNT):
		var state: Dictionary = Rules.new_scenario(index)
		expect(state["villagers"].size() == 8, "scene %d has eight villagers" % index)
		var ids: Dictionary = {}
		var initials: Dictionary = {}
		for p in state["villagers"]:
			ids[p["id"]] = true
			initials[str(p["name"]).substr(0, 1)] = true
			expect(Grid.cell_of(p).x >= 0 and Grid.cell_of(p).x < Grid.SIZE and Grid.cell_of(p).y >= 0
				and Grid.cell_of(p).y < Grid.SIZE, "scene %d villager %s starts on the square" % [index, p["id"]])
		expect(ids.size() == 8, "scene %d villager ids are unique" % index)
		expect(initials.size() == 8, "scene %d villagers have distinct initials" % index)
		var cells: Dictionary = {}
		for p in state["villagers"]:
			cells[Grid.cell_of(p)] = true
		expect(cells.size() == 8, "scene %d starts with one villager per cell" % index)
		expect(int(state["tick"]) == 0 and not bool(state["finished"]), "scene %d starts at tick 0" % index)
		expect((state["intention"] as Dictionary).is_empty(), "scene %d starts with no intention" % index)
		expect((Scenes.scene(index)["threads"] as Array).size() >= 2, "scene %d names its trouble threads" % index)


func _check_handmade_meltdown_and_solutions() -> void:
	for index in range(Scenes.HANDMADE):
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
	var generated_a: Dictionary = Rules.run(Rules.new_scenario(17))
	var generated_b: Dictionary = Rules.run(Rules.new_scenario(17))
	expect(_snapshot(generated_a) == _snapshot(generated_b), "a generated scene replays identically")


func _check_stepping_and_invariants() -> void:
	var state: Dictionary = Rules.new_scenario(0)
	var before: String = _snapshot(state)
	var next: Dictionary = Rules.step(state)
	expect(int(next["tick"]) == 1, "one step advances one tick")
	expect(_snapshot(state) == before, "step does not mutate its input")
	var current: Dictionary = state
	var invariant_ok: bool = true
	for _i in range(Rules.LOOP_TICKS):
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


## The twist, per scene: the grasping placement on the loudest villager at the
## blow-up moment is never full, while the recorded solution is an earlier full one.
func _check_twist_on_every_scene() -> void:
	var grasp_low: int = 99
	var scenes_checked: int = 0
	for index in range(Scenes.COUNT):
		var base: Dictionary = Rules.new_scenario(index)
		var baseline: Dictionary = Rules.run(base)
		var blow: Dictionary = Analysis.blow_up(baseline)
		expect(not blow.is_empty(), "scene %d has a blow-up moment" % index)
		if blow.is_empty():
			continue
		scenes_checked += 1
		var solution: Dictionary = Scenes.scene(index)["solution"]
		var letting_go: Dictionary = Rules.place_intention(base, str(solution["villager"]),
			str(solution["kind"]), int(solution["tick"]))
		expect(Rules.upset_count(Rules.run(letting_go["state"])) == 0,
			"scene %d letting go (earlier, %s on %s at tick %d) is full" % [index, solution["kind"], solution["villager"], solution["tick"]])
		expect(int(solution["tick"]) < int(blow["tick"]),
			"scene %d the letting-go tick %d comes before the blow-up tick %d" % [index, solution["tick"], blow["tick"]])
		var grasp: Array = Analysis.grasp_upsets(base, blow)
		for i in range(grasp.size()):
			expect(int(grasp[i]) > 0, "scene %d grasping %s at the blow-up is not full" % [index, Rules.KINDS[i]])
			grasp_low = mini(grasp_low, int(grasp[i]))
	expect(scenes_checked == Scenes.COUNT, "twist checked on every scene (%d of %d)" % [scenes_checked, Scenes.COUNT])
	print("Twist: %d scenes; the lowest grasping result is %d upset (letting go: 0)" % [scenes_checked, grasp_low])


func _check_onboarding_hides_the_rule() -> void:
	var text: String = Copy.HOW_TO_PLAY.to_lower()
	expect(text.contains("tap a villager"), "onboarding explains tapping a villager")
	expect(text.contains("place") and text.contains("play"), "onboarding explains Place and Play")
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 8, "hidden-rule word list is populated")
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(not text.contains(str(word).to_lower()), "onboarding does not say '%s'" % word)
	expect(Copy.HINT_FIRST.length() > 0 and Copy.HINT_PLAIN.length() > 0, "hint copy exists")


## Solution families: every scene records one intended family (its intention kind),
## at least four families appear, no family takes more than 40% of scenes, no two
## neighbouring scenes share a family, and the recorded solution uses the intended kind.
## The other kinds that also untangle the scene at the same villager and tick are listed.
func _check_families() -> void:
	var counts: Dictionary = {}
	var previous: String = ""
	var others_line: Array = []
	for index in range(Scenes.COUNT):
		var scene: Dictionary = Scenes.scene(index)
		var family: String = str(scene.get("family", ""))
		expect(Families.FAMILIES.has(family), "scene %d records a known family (%s)" % [index, family])
		counts[family] = int(counts.get(family, 0)) + 1
		expect(family != previous, "scene %d does not repeat the family of scene %d" % [index, index - 1])
		previous = family
		var solution: Dictionary = scene["solution"]
		expect(str(solution["kind"]) == family, "scene %d recorded solution uses its intended kind %s" % [index, family])
		var base: Dictionary = Rules.new_scenario(index)
		var working: Array = []
		for kind in Rules.KINDS:
			var placed: Dictionary = Rules.place_intention(base, str(solution["villager"]), str(kind), int(solution["tick"]))
			if bool(placed["ok"]) and Rules.upset_count(Rules.run(placed["state"])) == 0:
				working.append(str(kind))
		expect(working.has(family), "scene %d intended kind %s untangles at the recorded moment" % [index, family])
		if index >= Scenes.HANDMADE and working.size() > 1:
			others_line.append("%d:%s" % [index, ",".join(working)])
	expect(counts.size() >= 4, "at least four solution families appear (got %d)" % counts.size())
	for family in counts:
		expect(float(counts[family]) / Scenes.COUNT <= 0.40,
			"family %s takes at most 40%% of scenes (%d of %d)" % [family, counts[family], Scenes.COUNT])
	print("Families: %s" % JSON.stringify(counts))
	print("Other kinds that also untangle at the recorded moment (generated scenes): %s" % ("; ".join(others_line) if not others_line.is_empty() else "none"))
	var combined: int = 0
	for index in range(Scenes.HANDMADE, Scenes.COUNT):
		if bool(Scenes.scene(index).get("combined", false)):
			combined += 1
	expect(combined >= 3, "later scenes combine two families (%d combined)" % combined)


## A held snap prevents one snap and gives its villager no calm: the tension of the held
## villager is unchanged by the held tick, and the hold does not count as a raise.
## Other sources of tension (bumps, blocks, drops) are not touched by the hold.
func _check_held_insult_gives_no_calm() -> void:
	var base: Dictionary = Rules.new_scenario(4)
	var placed: Dictionary = Rules.place_intention(base, "ume", "hold_insult", 0)
	var state: Dictionary = placed["state"]
	var ume: int = Rules.index_of(state, "ume")
	var before: int = int(state["villagers"][ume]["tension"])
	var next: Dictionary = Rules.step(state)
	expect(_count_kind(next, "held") == 1, "hold back the insult stops the first snap of the upset villager")
	expect(int(next["villagers"][ume]["tension"]) == before,
		"a held snap gives no calm (tension %d before, %d after)" % [before, int(next["villagers"][ume]["tension"])])
	var untouched: Dictionary = Rules.place_intention(base, "ume", "hold_insult", 0)
	expect(_snapshot(untouched["state"]) == _snapshot(state), "the same placement gives the same state")


func _count_kind(state: Dictionary, kind: String) -> int:
	var count: int = 0
	for e in Rules.event_log(state):
		if e["kind"] == kind:
			count += 1
	return count
