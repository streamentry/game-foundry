extends SceneTree
## Move event copy for Stomplands. Prints "Events: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Events = preload("res://scripts/events.gd")

const ALLOWED: Array = ["hatch", "fight_won", "giant_fell", "wild_arrived", "power_up", "first_skyscraper", "rubble_cleared"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func cells(pairs: Dictionary) -> Array:
	var out: Array = []
	out.resize(Codes.CELLS)
	out.fill(Codes.EMPTY)
	for key in pairs.keys():
		out[int(key)] = int(pairs[key])
	return out


func giant(r: int, c: int, power: int, wild: bool) -> Dictionary:
	return {"r": r, "c": c, "power": power, "wild": wild}


func kinds(events: Array) -> Array:
	var out: Array = []
	for e: Dictionary in events:
		out.append(e["kind"])
	return out


func _initialize() -> void:
	_check_quiet()
	_check_hatch()
	_check_fight_won()
	_check_giant_fell()
	_check_wild_arrived()
	_check_power_up()
	_check_first_skyscraper()
	_check_rubble_cleared()
	_check_order()
	_check_headline()
	_check_inputs_unchanged()
	_check_determinism()
	_check_integration()
	print("Events: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_quiet() -> void:
	var before: Dictionary = Rules.custom(cells({0: Codes.HUT}), [])
	expect(Events.describe(before, before.duplicate(true)).is_empty(), "identical boards give no events")
	var after: Dictionary = before.duplicate(true)
	var board: Array = after["cells"]
	board[0] = Codes.EMPTY
	board[1] = Codes.HUT
	expect(Events.describe(before, after).is_empty(), "a plain slide with no giants is quiet")
	expect(Events.headline([]) == "", "a quiet move has an empty headline")


func _check_hatch() -> void:
	var before: Dictionary = Rules.custom(cells({}), [])
	var after: Dictionary = before.duplicate(true)
	(after["giants"] as Array).append(giant(0, 0, 3, false))
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["hatch"], "a new player giant gives exactly a hatch event")
	expect(events.size() == 1 and events[0]["text"] == "Your Giant hatched. Power 3.", "hatch text names the power")


func _check_fight_won() -> void:
	var before: Dictionary = Rules.custom(cells({}), [giant(0, 0, 5, false), giant(3, 3, 3, true)], {"wild_defeated": 0})
	var after: Dictionary = before.duplicate(true)
	var gs: Array = after["giants"]
	gs.remove_at(1)
	var survivor: Dictionary = gs[0]
	survivor["power"] = 4
	after["wild_defeated"] = 1
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["fight_won"], "a defeated wild giant gives exactly a fight_won event")
	expect(events.size() == 1 and events[0]["text"] == "Your Giant won the fight. Power 4.", "fight_won text uses the player's power after the fight")

	var lone_after: Dictionary = before.duplicate(true)
	var lone_gs: Array = lone_after["giants"]
	lone_gs.clear()
	lone_after["wild_defeated"] = 1
	var lone: Array = Events.describe(before, lone_after)
	expect(kinds(lone) == ["fight_won", "giant_fell"], "a fight the player does not survive is fight_won then giant_fell")
	expect(lone.size() == 2 and lone[0]["text"] == "A Wild Giant was defeated.", "fight_won falls back when the player is gone")


func _check_giant_fell() -> void:
	var before: Dictionary = Rules.custom(cells({}), [giant(0, 0, 1, false)])
	var after: Dictionary = before.duplicate(true)
	after["giants"] = []
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["giant_fell"], "losing the player giant gives exactly a giant_fell event")
	expect(events.size() == 1 and events[0]["text"] == "Your Giant fell. Keep building, two Skyscrapers hatch a new one.", "giant_fell text is calm and plain")


func _check_wild_arrived() -> void:
	var before: Dictionary = Rules.custom(cells({}), [])
	var after: Dictionary = before.duplicate(true)
	(after["giants"] as Array).append(giant(0, 3, 3, true))
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["wild_arrived"], "a new wild giant gives exactly a wild_arrived event")
	expect(events.size() == 1 and events[0]["text"] == "A Wild Giant arrived. Power 3.", "wild_arrived text names the power")

	var two: Dictionary = before.duplicate(true)
	(two["giants"] as Array).append(giant(0, 3, 3, true))
	(two["giants"] as Array).append(giant(3, 3, 4, true))
	var two_events: Array = Events.describe(before, two)
	expect(two_events.size() == 1 and two_events[0]["text"] == "A Wild Giant arrived. Power 4.", "wild_arrived uses the newest wild giant's power")


func _check_power_up() -> void:
	var before: Dictionary = Rules.custom(cells({}), [giant(0, 0, 3, false)])
	var after: Dictionary = before.duplicate(true)
	var up_gs: Array = after["giants"]
	var player: Dictionary = up_gs[0]
	player["power"] = 5
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["power_up"], "a higher player power gives exactly a power_up event")
	expect(events.size() == 1 and events[0]["text"] == "Your Giant crushed a Skyscraper. Power 5.", "power_up text names the new power")


func _check_first_skyscraper() -> void:
	var before: Dictionary = Rules.custom(cells({0: Codes.TOWER}), [])
	var after: Dictionary = Rules.custom(cells({0: Codes.SKYSCRAPER}), [])
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["first_skyscraper"], "the first Skyscraper gives exactly a first_skyscraper event")
	expect(events.size() == 1 and events[0]["text"] == "A Skyscraper rises. Merge two to hatch your Giant.", "first_skyscraper text is calm and plain")

	var again_before: Dictionary = Rules.custom(cells({0: Codes.SKYSCRAPER}), [])
	var again_after: Dictionary = Rules.custom(cells({0: Codes.SKYSCRAPER, 1: Codes.HUT}), [])
	expect(Events.describe(again_before, again_after).is_empty(), "a later Skyscraper is not a first_skyscraper")


func _check_rubble_cleared() -> void:
	var before: Dictionary = Rules.custom(cells({0: Codes.RUBBLE, 1: Codes.RUBBLE}), [], {"score": 0})
	var after: Dictionary = Rules.custom(cells({}), [], {"score": 10})
	var events: Array = Events.describe(before, after)
	expect(kinds(events) == ["rubble_cleared"], "clearing two Rubble with 10 points gives exactly a rubble_cleared event")
	expect(events.size() == 1 and events[0]["text"] == "Rubble cleared. Plus 10 points.", "rubble_cleared text names the points")

	var kept: Dictionary = Rules.custom(cells({0: Codes.RUBBLE, 1: Codes.RUBBLE}), [], {"score": 0})
	kept["score"] = 10
	expect(Events.describe(before, kept).is_empty(), "unchanged Rubble count is not rubble_cleared")


func _check_order() -> void:
	var before: Dictionary = Rules.custom(cells({}), [])
	var after: Dictionary = before.duplicate(true)
	(after["giants"] as Array).append(giant(0, 0, 3, false))
	(after["giants"] as Array).append(giant(0, 3, 3, true))
	expect(kinds(Events.describe(before, after)) == ["hatch", "wild_arrived"], "hatch comes before wild_arrived")

	var rubble_before: Dictionary = Rules.custom(cells({0: Codes.RUBBLE, 1: Codes.RUBBLE}), [])
	var rubble_after: Dictionary = Rules.custom(cells({}), [giant(0, 3, 3, true)], {"score": 10})
	expect(kinds(Events.describe(rubble_before, rubble_after)) == ["wild_arrived", "rubble_cleared"], "wild_arrived comes before rubble_cleared")


func _check_headline() -> void:
	var before: Dictionary = Rules.custom(cells({}), [])
	var after: Dictionary = before.duplicate(true)
	(after["giants"] as Array).append(giant(0, 0, 3, false))
	expect(Events.headline(Events.describe(before, after)) == "Your Giant hatched. Power 3.", "headline is the first event text")
	expect(Events.headline([{"kind": "x", "text": "abc"}]) == "abc", "headline reads the first text")


func _check_inputs_unchanged() -> void:
	var before: Dictionary = Rules.custom(cells({0: Codes.RUBBLE, 1: Codes.RUBBLE}), [giant(0, 3, 3, true)], {"score": 0})
	var after: Dictionary = Rules.custom(cells({12: Codes.HUT}), [giant(0, 0, 3, false)], {"score": 10})
	var before_copy: Dictionary = before.duplicate(true)
	var after_copy: Dictionary = after.duplicate(true)
	Events.describe(before, after)
	expect(before == before_copy, "describe does not change the before board")
	expect(after == after_copy, "describe does not change the after board")


func _check_determinism() -> void:
	var before: Dictionary = Rules.custom(cells({}), [giant(0, 0, 3, false)])
	var after: Dictionary = before.duplicate(true)
	(after["giants"] as Array).append(giant(0, 3, 3, true))
	expect(Events.describe(before, after) == Events.describe(before, after), "describe gives the same output twice")


func _check_integration() -> void:
	var hatches: int = 0
	var all_ok: bool = true
	for seed_value in range(1, 21):
		var st: Dictionary = Rules.new_game(seed_value)
		for step in range(400):
			var nxt: Dictionary = {}
			for offset in range(4):
				var cand: Dictionary = Rules.apply_move(st, Codes.DIRS[(step + offset) % 4])
				if bool(cand["changed"]):
					nxt = cand
					break
			if nxt.is_empty():
				break
			for e: Dictionary in Events.describe(st, nxt):
				if str(e["text"]).strip_edges() == "" or not ALLOWED.has(e["kind"]):
					all_ok = false
				if e["kind"] == "hatch":
					hatches += 1
			st = nxt
	expect(all_ok, "every real move event has text and an allowed kind")
	expect(hatches > 0, "at least one hatch happens across seeds 1..20")
