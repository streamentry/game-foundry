extends RefCounted
## Pure one-move suggestion for Monsoon Arcology. No Node access and no RNG:
## each direction is simulated in the same order as Rules.apply_move, but
## nothing spawns, so the game's random state is never read or changed.

const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")

const ORDER: Array = ["up", "left", "right", "down"]
const CORNERS: Array = [0, 3, 12, 15]
const EMPTY_WEIGHT: int = 10
const WILT_PENALTY: int = 40
const CRUSH_PENALTY: int = 40
const CORNER_BONUS: int = 15
## Penalty for each possible spawn cell that would leave no legal move.
const STUCK_PENALTY: int = 400
## Only look ahead at spawn cells when the board is this crowded (keeps the tip cheap).
const LOOKAHEAD_EMPTY: int = 4


## The suggested direction and a calm reason, or {} when the game is over or
## no swipe changes the board. Ties keep the earlier direction in ORDER.
static func best_direction(state: Dictionary) -> Dictionary:
	if bool(state["over"]):
		return {}
	var grid: Array = state["grid"]
	var season: String = Climate.season_at(int(state["moves"]))
	var options: Array = []
	for direction in ORDER:
		var option: Dictionary = _simulate(grid, direction, season)
		if option.is_empty():
			continue
		option["stuck"] = _stuck_spawns(option["grid"], int(state["moves"]) + 1)
		option["direction"] = direction
		option["score"] = _score(option)
		options.append(option)
	if options.is_empty():
		return {}
	var best: Dictionary = options[0]
	for option in options:
		if int(option["score"]) > int(best["score"]):
			best = option
	return {"direction": str(best["direction"]), "reason": _reason(best, options, season)}


## Mirrors Rules.apply_move without the spawn. Returns {} when the first slide changes nothing.
static func _simulate(grid: Array, direction: String, season: String) -> Dictionary:
	var first: Dictionary = Rules.slide(grid, direction, season)
	if first["grid"] == grid:
		return {}
	var work: Array = first["grid"]
	var gained: int = int(first["gained"])
	var crushed: int = 0
	if season == Climate.MONSOON and direction == "down":
		var crush: Dictionary = Rules.crush_seeds(work)
		work = crush["grid"]
		crushed = int(crush["count"])
		var second: Dictionary = Rules.slide(work, direction, season)
		work = second["grid"]
		gained += int(second["gained"])
	var wilted: int = 0
	if season == Climate.HEATWAVE:
		var wilt: Dictionary = Rules.wilt_top_row(work)
		work = wilt["grid"]
		wilted = int(wilt["count"])
	return {
		"gained": gained,
		"crushed": crushed,
		"wilted": wilted,
		"empty": _empty_cells(work),
		"corner": _top_in_corner(work),
		"grid": work,
	}


static func _score(option: Dictionary) -> int:
	var score: int = int(option["gained"]) + EMPTY_WEIGHT * int(option["empty"])
	score -= WILT_PENALTY * int(option["wilted"]) + CRUSH_PENALTY * int(option["crushed"])
	if bool(option["corner"]):
		score += CORNER_BONUS
	score -= STUCK_PENALTY * int(option.get("stuck", 0))
	return score


## How many empty cells would leave no legal move if a Seed or Water landed there.
## Every empty cell is tried with both kinds; the game's random state is never read.
static func _stuck_spawns(grid: Array, moves_after: int) -> int:
	if _empty_cells(grid) > LOOKAHEAD_EMPTY:
		return 0
	var count: int = 0
	for index in range(grid.size()):
		if grid[index] != null:
			continue
		for cell in [Rules.plant(1), {"kind": "water", "tier": 1}]:
			var trial: Array = grid.duplicate(true)
			trial[index] = cell
			if not Rules.has_legal_move({"grid": trial, "moves": moves_after}):
				count += 1
	return count


static func _reason(best: Dictionary, options: Array, season: String) -> String:
	var direction: String = str(best["direction"])
	var text: String = "Try %s: " % direction.capitalize()
	var gained: int = int(best["gained"])
	if gained > 0:
		text += "it merges plants for +%d" % gained
	else:
		var empty: int = int(best["empty"])
		text += "it keeps the board open with %d empty %s" % [empty, "space" if empty == 1 else "spaces"]
	if season == Climate.HEATWAVE and int(best["wilted"]) == 0 and _other_wilts(options, direction):
		text += " and nothing wilts"
	if season == Climate.MONSOON and direction != "down" and _down_crushes(options):
		text += " and avoids a mudslide"
	return text + "."


static func _other_wilts(options: Array, direction: String) -> bool:
	for option in options:
		if str(option["direction"]) != direction and int(option["wilted"]) > 0:
			return true
	return false


static func _down_crushes(options: Array) -> bool:
	for option in options:
		if str(option["direction"]) == "down" and int(option["crushed"]) > 0:
			return true
	return false


## True when a plant of the highest tier on the board sits in a corner.
static func _top_in_corner(grid: Array) -> bool:
	var top: int = Rules.max_plant_tier(grid)
	if top == 0:
		return false
	for index in CORNERS:
		if Rules.is_plant(grid[index]) and int((grid[index] as Dictionary)["tier"]) == top:
			return true
	return false


static func _empty_cells(grid: Array) -> int:
	var count: int = 0
	for cell in grid:
		if cell == null:
			count += 1
	return count
