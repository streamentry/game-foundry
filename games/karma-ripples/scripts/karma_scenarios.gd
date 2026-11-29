extends RefCounted
## Ripples scenarios (MM-007). Indices 0-2 are handmade; 3 onward are generated
## from trouble threads (karma_generator.gd) using accepted attempts in karma_attempts.gd.
## Cells are [x, y] on a 7 x 7 square. The well is an impassable wall.
## Each scene lists one known untangling placement (solution) for tests and hints.

const Generator = preload("res://scripts/karma_generator.gd")

const HANDMADE: int = 3
const GENERATED: int = 60
const COUNT: int = HANDMADE + GENERATED


static func scene(index: int) -> Dictionary:
	match index:
		0:
			return _bread_day()
		1:
			return _rain_at_well()
		2:
			return _fair_day()
	if index < 0 or index >= COUNT:
		return {}
	return Generator.build(index, Generator.attempt_for(index))


static func _bread_day() -> Dictionary:
	return {
		"title": "Bread Day",
		"walls": [[3, 3]],
		"villagers": _cast({}),
		"family": "hold_insult",
		"threads": ["first speaker", "walker", "second pair"],
		"solution": {"villager": "tobin", "kind": "hold_insult", "tick": 2},
	}


## Two threads share one bump. Thread A: Tobin rushes Mara in the north lane and
## the snaps spread to Ilse and Doru. Thread B: Hesk is stuck behind Ilse, and
## Ilse's snaps carry on to Wren and Pell by the well. Patience on Mara before
## the bump stops thread A, and thread B then has nothing to feed on.
static func _rain_at_well() -> Dictionary:
	return {
		"title": "Rain at the Well",
		"walls": [[3, 3]],
		"villagers": _cast({
			"mara": {"rush": true, "tension": 2},
			"tobin": {"rush": true, "tension": 1},
			"ilse": {"tension": 2},
			"hesk": {"tension": 2},
			"juno": {"tension": 0},
			"doru": {"route": [[2, 3, 20]]},
			"pell": {"route": [[3, 4, 5]], "tension": 1},
			"wren": {"route": [[4, 5, 0], [4, 3, 5]], "tension": 1},
		}),
		"family": "patience",
		"threads": ["north lane bump", "well queue", "tinder cluster"],
		"solution": {"villager": "mara", "kind": "patience", "tick": 0},
	}


static func _fair_day() -> Dictionary:
	return {
		"title": "Fair Day",
		"walls": [[3, 3]],
		"villagers": _cast({
			"juno": {"tension": 1, "route": [[6, 6, 0], [2, 6, 0], [2, 4, 0]]},
			"hesk": {"tension": 2},
			"ilse": {"tension": 2, "route": [[1, 2, 2], [3, 2, 16], [5, 2, 0]]},
		}),
		"family": "hold_door",
		"threads": ["well queue", "tinder cluster"],
		"solution": {"villager": "ilse", "kind": "hold_door", "tick": 4},
	}


## Base cast of eight villagers. Overrides replace individual fields per scene.
static func _cast(overrides: Dictionary) -> Array:
	var base: Array = [
		_person("mara", "Mara", "baker", [6, 1], 0,
			[[1, 1, 0]], true, false),
		_person("tobin", "Tobin", "courier", [0, 1], 0,
			[[6, 1, 0], [6, 5, 4]], false, true),
		_person("ilse", "Ilse", "fruit seller", [1, 2], 2,
			[[1, 2, 2], [3, 2, 12], [5, 2, 0]], false, false),
		_person("doru", "Doru", "well keeper", [2, 3], 0,
			[[2, 3, 30]], false, false),
		_person("wren", "Wren", "weaver", [0, 5], 0,
			[[4, 5, 0], [4, 3, 8]], false, false),
		_person("pell", "Pell", "carpenter", [6, 4], 0,
			[[3, 4, 6]], false, false),
		_person("juno", "Juno", "child", [6, 6], 0,
			[[2, 6, 0], [2, 4, 0]], false, false),
		_person("hesk", "Hesk", "elder", [0, 0], 0,
			[[0, 0, 4], [2, 0, 0], [3, 2, 0]], false, false),
	]
	var people: Array = []
	for person in base:
		var changes: Dictionary = overrides.get(person["id"], {})
		for key in changes:
			person[key] = changes[key]
		people.append(person)
	return people


static func _person(id: String, who: String, role: String, pos: Array, tension: int,
		route: Array, rush: bool, carries: bool) -> Dictionary:
	return {
		"id": id, "name": who, "role": role, "pos": pos, "tension": tension,
		"route": route, "rush": rush, "carries": carries,
	}
