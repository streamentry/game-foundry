extends RefCounted
## Deterministic catalogue of gardens. garden(i) always returns the same layout,
## seed, banking target and placement budget for index i. Pure: no Node or clock.
## Six stages of ten gardens: 4x4 open, 4x4 with three tiles, 5x5, 5x5 with holes,
## 6x6, and 6x6 with holes. Ageing gets faster and budgets tighter as the index grows.

const COUNT: int = 60
const SEED_BASE: int = 4801

## One row per stage of ten gardens. dust: range of turns before a tile turns to
## dust (ageing speed). lock: share of playable squares that must hold dust before
## the garden locks. budget: placements as a share of playable squares, tightening
## across the stage. share: the stage's banking target as a share of the sweep-near-peak
## result with the full budget (rises by stage, so the ramp gets harder).
const STAGES: Array = [
	{"w": 4, "h": 4, "holes": 0, "kinds": [1, 2], "dust": [7, 7], "lock": 0.5, "budget": [2.2, 2.0], "share": 0.30},
	{"w": 4, "h": 4, "holes": 0, "kinds": [1, 2, 3], "dust": [6, 7], "lock": 0.5, "budget": [2.0, 1.9], "share": 0.33},
	{"w": 5, "h": 5, "holes": 0, "kinds": [1, 2, 3], "dust": [6, 6], "lock": 0.5, "budget": [1.9, 1.7], "share": 0.37},
	{"w": 5, "h": 5, "holes": 3, "kinds": [1, 2, 3], "dust": [5, 6], "lock": 0.5, "budget": [1.7, 1.6], "share": 0.38},
	{"w": 6, "h": 6, "holes": 0, "kinds": [1, 2, 3], "dust": [5, 6], "lock": 0.5, "budget": [1.6, 1.5], "share": 0.40},
	{"w": 6, "h": 6, "holes": 4, "kinds": [1, 2, 3], "dust": [4, 6], "lock": 0.5, "budget": [1.5, 1.4], "share": 0.42},
]

## Banking target per garden. Calibrated once with tests/sim_policies.gd:
## target = max(cling result + 1, floor(stage share x sweep-near-peak result with the full budget)).
## So every garden is passable by sweeping near the peak, and out of reach by clinging.
## tests/test_levels.gd re-checks both claims for every garden.
const TARGETS: Array = [
	54, 54, 54, 53, 53, 52, 51, 53, 50, 52,
	85, 81, 78, 73, 75, 75, 52, 75, 77, 72,
	133, 132, 124, 130, 126, 125, 83, 122, 81, 119,
	106, 72, 109, 107, 68, 100, 99, 100, 71, 98,
	173, 161, 163, 112, 164, 159, 110, 165, 110, 157,
	151, 146, 148, 155, 152, 141, 141, 103, 136, 100,
]

## Short names for the sixty gardens, ten per stage. Original, plain nouns.
const NAMES: Array = [
	"Gate Stones", "Bare Corner", "First Light", "Low Wall", "Quiet Step", "Shade Line", "Swept Path", "Small Hours", "Clay Pot", "Door Sill",
	"Still Water", "Well Rope", "Rain Barrel", "Lotus Bud", "Stone Basin", "Dew Morning", "Copper Ladle", "Moss Edge", "Pond Ring", "Reed Bank",
	"Long Terrace", "Tea Steps", "Lantern Row", "Plum Shade", "Gravel Rake", "Willow Bend", "Kiln Yard", "Bamboo Rail", "Ash Lane", "Bell Hook",
	"Broken Rim", "Three Rocks", "Split Stone", "Island Bed", "Crane Rock", "Gap Path", "Cracked Bowl", "Hidden Bend", "Rock Pool", "Mended Jar",
	"Wide Lawn", "Pine Hall", "Cedar Walk", "Bridge Rail", "Long Shadow", "Open Court", "Evening Gate", "Lamp Garden", "Ferry Steps", "Autumn Square",
	"Old Cloister", "Worn Steps", "Last Lantern", "Gold Seam", "Fallen Plum", "Bare Branch", "Winter Pond", "Late Bell", "Dust Road", "Kept Gold",
]
## One group name per stage, and what is new in it.
const STAGE_NAMES: Array = ["Courtyard", "Well Court", "Terrace", "Rock Garden", "Hall Lawn", "Old Cloister"]
const STAGE_NOTES: Array = [
	"New here: Stone and Reed on a 4 x 4 garden. Tiles age, turn to dust, and a Sweep banks points.",
	"New here: Pool tiles. Some gardens age a turn faster.",
	"New here: a larger 5 x 5 garden.",
	"New here: holes at the edge of the garden.",
	"New here: a 6 x 6 garden and fewer placements.",
	"New here: holes on the 6 x 6 garden, and the fastest ageing.",
]


static func count() -> int:
	return COUNT


static func stage_name(stage: int) -> String:
	return String(STAGE_NAMES[clampi(stage, 0, STAGE_NAMES.size() - 1)])


static func stage_note(stage: int) -> String:
	return String(STAGE_NOTES[clampi(stage, 0, STAGE_NOTES.size() - 1)])


static func garden(index: int) -> Dictionary:
	var i: int = clampi(index, 0, COUNT - 1)
	var stage_index: int = i / 10
	var stage: Dictionary = STAGES[stage_index]
	var position: float = float(i - stage_index * 10) / 9.0
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED_BASE + i * 7919
	var width: int = int(stage["w"])
	var height: int = int(stage["h"])
	var holes: Array = _holes(rng, width, height, int(stage["holes"]))
	var playable: int = width * height - holes.size()
	var dust_pair: Array = stage["dust"]
	var dust_age: int = rng.randi_range(int(dust_pair[0]), int(dust_pair[1]))
	var lock_dust: int = maxi(3, roundi(float(playable) * float(stage["lock"])))
	var budget_pair: Array = stage["budget"]
	var budget: float = lerpf(float(budget_pair[0]), float(budget_pair[1]), position)
	return {
		"index": i,
		"stage": stage_index,
		"name": "Garden %d" % (i + 1),
		"title": String(NAMES[i]),
		"size": "%d x %d" % [width, height],
		"seed": SEED_BASE + i * 31,
		"playable": playable,
		"target": int(TARGETS[i]),
		"placements": maxi(1, roundi(float(playable) * budget)),
		"layout": {
			"w": width,
			"h": height,
			"holes": holes,
			"dust_age": dust_age,
			"lock_dust": lock_dust,
			"kinds": _kinds(rng, stage["kinds"]),
		},
	}


## Tile kinds for a garden: the stage's full list, or one tile fewer on a third
## of the gardens so the tile choice varies. Never fewer than two tiles.
static func _kinds(rng: RandomNumberGenerator, stage_kinds: Array) -> Array:
	var kinds: Array = stage_kinds.duplicate()
	if kinds.size() > 2 and rng.randi_range(0, 2) == 0:
		kinds.remove_at(rng.randi_range(0, kinds.size() - 1))
	return kinds


## Up to `count` holes on the outer ring that keep the open squares connected.
static func _holes(rng: RandomNumberGenerator, width: int, height: int, count: int) -> Array:
	var holes: Array = []
	if count <= 0:
		return holes
	var edge: Array = []
	for index in range(width * height):
		var col: int = index % width
		var row: int = floori(float(index) / float(width))
		if row == 0 or row == height - 1 or col == 0 or col == width - 1:
			edge.append(index)
	for step in range(edge.size() - 1, 0, -1):
		var pick: int = rng.randi_range(0, step)
		var swap: int = edge[pick]
		edge[pick] = edge[step]
		edge[step] = swap
	for candidate in edge:
		if holes.size() >= count:
			break
		var trial: Array = holes.duplicate()
		trial.append(candidate)
		if _connected(width, height, trial):
			holes = trial
	return holes


static func _connected(width: int, height: int, holes: Array) -> bool:
	var total: int = width * height
	var start: int = -1
	for index in range(total):
		if not holes.has(index):
			start = index
			break
	if start < 0:
		return false
	var seen: Dictionary = {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var index: int = queue.pop_back()
		var col: int = index % width
		var row: int = floori(float(index) / float(width))
		var next: Array = []
		if col > 0:
			next.append(index - 1)
		if col < width - 1:
			next.append(index + 1)
		if row > 0:
			next.append(index - width)
		if row < height - 1:
			next.append(index + width)
		for neighbour in next:
			if not holes.has(neighbour) and not seen.has(neighbour):
				seen[neighbour] = true
				queue.append(neighbour)
	return seen.size() == total - holes.size()
