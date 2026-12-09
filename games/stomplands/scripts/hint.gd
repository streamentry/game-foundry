extends RefCounted
## Deterministic one-move hint for the board. Pure: it never mutates its input and
## uses no randomness, because Rules.turn_only resolves slides and giant steps
## without spawning a building.

const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Giants = preload("res://scripts/giants.gd")

const EMPTY_WEIGHT: int = 4
const POWER_WEIGHT: int = 40
const HATCH_BONUS: int = 200
const FIGHT_BONUS: int = 300
const FALL_PENALTY: int = 500
const CORNER_BONUS: int = 15
## Reading-order indices of the four corner cells on the 5x5 board.
const CORNERS: Array = [0, 4, 20, 24]


## Best swipe for the state as {"dir": String, "reason": String}, or {} when the
## game is over. Ties keep the earlier entry of Codes.DIRS.
static func suggest(state: Dictionary) -> Dictionary:
	if bool(state.get("over", false)):
		return {}
	var best_dir: String = ""
	var best_result: Dictionary = {}
	var best_score: int = 0
	for dir: String in Codes.DIRS:
		var result: Dictionary = Rules.turn_only(state, dir)
		if not bool(result["changed"]):
			continue
		var s: int = _score(state, result)
		if best_dir.is_empty() or s > best_score:
			best_dir = dir
			best_result = result
			best_score = s
	if best_dir.is_empty():
		return {}
	var reason: String = _reason(state, best_result)
	return {"dir": best_dir, "reason": "Try %s: %s." % [dir_label(best_dir), reason]}


## Capitalised swipe name for display: "up" becomes "Up".
static func dir_label(dir: String) -> String:
	return dir.substr(0, 1).to_upper() + dir.substr(1)


static func _score(state: Dictionary, result: Dictionary) -> int:
	var s: int = int(result["score"]) - int(state["score"])
	s += EMPTY_WEIGHT * _empty_cells(result)
	if _hatched(state, result):
		s += HATCH_BONUS
	if _won_fight(state, result):
		s += FIGHT_BONUS
	if _player_power(state) >= 0 and _player_power(result) < 0:
		s -= FALL_PENALTY
	s += POWER_WEIGHT * _power_delta(state, result)
	if CORNERS.has(Giants.highest_building(result["cells"])):
		s += CORNER_BONUS
	return s


## The most important thing the move does, as a calm sentence fragment.
static func _reason(state: Dictionary, result: Dictionary) -> String:
	if _hatched(state, result):
		return "your Giant hatches"
	if _won_fight(state, result):
		return "your Giant wins its fight"
	if _power_delta(state, result) > 0:
		return "your Giant gains power"
	var before: Array = _tier_counts(state["cells"])
	var after: Array = _tier_counts(result["cells"])
	var merged: int = _merged_tier(before, after)
	if merged >= 0:
		return "two %ss merge" % [Codes.NAMES[merged]]
	if int(after[Codes.RUBBLE]) < int(before[Codes.RUBBLE]):
		return "Rubble clears"
	return "it keeps the most open space"


static func _hatched(state: Dictionary, result: Dictionary) -> bool:
	# Player presence, not hatch_move: a Giant can hatch again after the first one fell.
	return Giants.player_index(state) < 0 and Giants.player_index(result) >= 0


static func _won_fight(state: Dictionary, result: Dictionary) -> bool:
	return int(result["wild_defeated"]) > int(state["wild_defeated"])


## Player Giant power, or -1 when the player has no Giant.
static func _player_power(st: Dictionary) -> int:
	var k: int = Giants.player_index(st)
	if k < 0:
		return -1
	return int((st["giants"] as Array)[k]["power"])


## Power change of an existing player Giant; 0 when it is absent before or after.
static func _power_delta(state: Dictionary, result: Dictionary) -> int:
	var before: int = _player_power(state)
	var after: int = _player_power(result)
	if before < 0 or after < 0:
		return 0
	return after - before


static func _empty_cells(st: Dictionary) -> int:
	var owners: Dictionary = Giants.occupancy(st["giants"])
	var cells: Array = st["cells"]
	var n: int = 0
	for i in range(cells.size()):
		if int(cells[i]) == Codes.EMPTY and not owners.has(i):
			n += 1
	return n


## Count of each cell code, indexed by code (0 through RUBBLE).
static func _tier_counts(cells: Array) -> Array:
	var counts: Array = []
	counts.resize(Codes.RUBBLE + 1)
	counts.fill(0)
	for v in cells:
		counts[int(v)] = int(counts[int(v)]) + 1
	return counts


## Highest source tier t whose merged result (tier t + 1) gained tiles, or -1.
## Crushing and sliding never create buildings, so a rise in t + 1 means a merge.
static func _merged_tier(before: Array, after: Array) -> int:
	for tier in range(Codes.MAX_TIER - 1, Codes.HUT - 1, -1):
		if int(after[tier + 1]) > int(before[tier + 1]):
			return tier
	return -1
