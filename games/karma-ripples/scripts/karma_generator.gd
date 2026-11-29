extends RefCounted
## Builds generated Ripples mornings (MM-007) from an index and an accepted attempt.
## Scene index i >= 3 gets family FAMILIES[(i - 2) % 4], so no two neighbouring scenes share
## a family and each family is 25% of the generated scenes. Difficulty bands (10 scenes
## each) narrow the timing window and add stalls and a dropped load. Later patience scenes
## are combined: the rusher also meets a carrier, and only patience on the rusher resolves
## both. The same (index, attempt) always gives the same scene.

const Rng = preload("res://scripts/karma_random.gd")
const Families = preload("res://scripts/karma_families.gd")
const Attempts = preload("res://scripts/karma_attempts.gd")

const WELL: Array = [3, 3]
const COMBINE_FROM_BAND: int = 4
const NAMES: Array = [
	"Anka", "Bram", "Corin", "Doru", "Eli", "Fenna", "Gilda", "Hesk",
	"Ilse", "Juno", "Kasia", "Lio", "Mara", "Nell", "Oda", "Pell",
	"Quin", "Rada", "Sela", "Tobin", "Ume", "Vera", "Wren", "Yara",
]
const ROLES: Array = [
	"baker", "courier", "fruit seller", "well keeper", "weaver", "carpenter",
	"child", "elder", "cooper", "potter", "miller", "dyer", "ferryman", "shepherd",
	"net mender", "reed cutter", "bell ringer", "stonemason", "tanner", "gardener",
	"glazier", "rope maker", "basket maker", "scribe",
]
const TITLES: Array = [
	"Cart Lane", "Bread Queue", "Water Morning", "Fish Day", "Loom Street", "Bell Tower",
	"Market Gate", "Lamp Lighting", "Shearing Day", "Wash Day", "Hay Cart", "Drying Roofs",
	"Bridge Steps", "Orchard Path", "Chapel Steps", "Dye Vats", "Ferry Queue", "Tile Yard",
	"Net Mending", "Nut Harvest", "Bakers Row", "Sheep Pen", "Clay Pit", "Rope Walk",
]


## The intended family for a scene index (handmade scenes 0-2 are recorded in their dicts).
static func family_for(index: int) -> String:
	return str(Families.FAMILIES[(index - 2) % Families.FAMILIES.size()])


static func band_for(index: int) -> int:
	return clampi((index - 3) / 10, 0, 5)


## Attempt number recorded for an index, or 0 when none is recorded.
static func attempt_for(index: int) -> int:
	var entry: Dictionary = Attempts.entry_for(index)
	return int(entry.get("a", 0))


## Scenario dictionary in the same shape as the handmade scenes.
static func build(index: int, attempt: int) -> Dictionary:
	var r: Dictionary = Rng.seeded(index * 7919 + attempt * 104729 + 17)
	var family: String = family_for(index)
	var band: int = band_for(index)
	var combined: bool = family == "patience" and band >= COMBINE_FROM_BAND
	var stalls: int = Rng.pick(r, 3) if band >= 3 else 0
	var names: Array = Rng.shuffled(r, NAMES)
	var roles: Array = Rng.shuffled(r, ROLES)
	var d: Dictionary = {
		"walls": [WELL.duplicate()], "used": {}, "persons": [],
		"next": 0, "lane_y": -1, "lane_x": -1, "root_cell": Vector2i(-9, -9),
	}
	Families.claim(d, Vector2i(WELL[0], WELL[1]))
	for i in range(8):
		(d["persons"] as Array).append({
			"id": str(names[i]).to_lower(), "name": names[i], "role": roles[i],
			"pos": [0, 0], "tension": 0, "route": [], "rush": false, "carries": false,
		})
	d["hops"] = 2 if band >= 3 else 1
	var threads: Array = Families.build(family, d, r, band, combined, stalls)
	if combined:
		threads.append("dropped load")
	Families.background(d, r)
	if not _valid(d):
		return {}
	var solution: Dictionary = Attempts.entry_for(index)
	return {
		"title": "%s %d" % [TITLES[Rng.pick(r, TITLES.size())], index - 2],
		"walls": d["walls"],
		"villagers": d["persons"],
		"threads": threads,
		"family": family,
		"combined": combined,
		"solution": {
			"villager": str(solution.get("villager", "")),
			"kind": str(solution.get("kind", family)),
			"tick": int(solution.get("tick", 0)),
		},
	}


## Every villager on its own free in-bounds cell, and every slot filled.
static func _valid(d: Dictionary) -> bool:
	var seen: Dictionary = {}
	if int(d["next"]) != (d["persons"] as Array).size():
		return false
	for p in d["persons"]:
		var c := Vector2i(int(p["pos"][0]), int(p["pos"][1]))
		if c.x < 0 or c.y < 0 or c.x >= 7 or c.y >= 7 or seen.has(c):
			return false
		if (d["walls"] as Array).has([c.x, c.y]):
			return false
		seen[c] = true
	return true
