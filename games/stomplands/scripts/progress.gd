extends RefCounted
## Local, offline save: the current game and the best score in one versioned JSON
## file. Loads validate every field and fall back to a fresh game on tampering.

const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Giants = preload("res://scripts/giants.gd")
const Prng = preload("res://scripts/prng.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://stomplands_v1.json"
const MAX_NUMBER: int = 1000000000
const MAX_POWER: int = 100000


static func fresh_game() -> Dictionary:
	return Rules.new_game(int(Time.get_unix_time_from_system()) ^ randi())


## Returns {"best": int, "game": Dictionary}.
static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return _fallback()
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return _fallback()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return _fallback()
	return validated(parser.data)


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return _fallback()
	var data: Dictionary = raw
	if not _is_whole(data.get("version", null), VERSION, VERSION):
		return _fallback()
	var best_raw: Variant = data.get("best", null)
	var best: int = int(best_raw) if _is_whole(best_raw, 0, MAX_NUMBER) else 0
	var game: Dictionary = _valid_game(data.get("game", null))
	if game.is_empty():
		game = fresh_game()
	return {"best": best, "game": game}


## Writes atomically: temp file first, then rename over the real save.
static func save(best: int, game: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var body: Dictionary = game.duplicate(true)
	body.erase("changed")
	file.store_string(JSON.stringify({"version": VERSION, "best": best, "game": body}))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func _fallback() -> Dictionary:
	return {"best": 0, "game": fresh_game()}


static func _is_whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)


static func _valid_game(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if not _is_whole(d.get("version", null), VERSION, VERSION):
		return {}
	var cells: Array = _cells_of(d.get("cells", null))
	if cells.is_empty():
		return {}
	var giants: Variant = _giants_of(d.get("giants", null), cells)
	if giants == null:
		return {}
	if not (_is_whole(d.get("score", null), 0, MAX_NUMBER)
			and _is_whole(d.get("moves", null), 0, MAX_NUMBER)
			and _is_whole(d.get("hatch_move", null), -1, MAX_NUMBER)
			and _is_whole(d.get("wild_defeated", null), 0, MAX_NUMBER)
			and _is_whole(d.get("rng", null), 1, Prng.MASK)
			and typeof(d.get("wild_due", null)) == TYPE_BOOL):
		return {}
	var hatch: int = int(d["hatch_move"])
	if hatch > int(d["moves"]):
		return {}
	var players: int = 0
	var wilds: int = 0
	for g: Dictionary in giants:
		if bool(g["wild"]):
			wilds += 1
		else:
			players += 1
	if players > 1:
		return {}
	if (players + wilds > 0 or bool(d["wild_due"])) and hatch < 0:
		return {}
	var game: Dictionary = {
		"version": VERSION,
		"cells": cells,
		"giants": giants,
		"score": int(d["score"]),
		"moves": int(d["moves"]),
		"hatch_move": hatch,
		"wild_defeated": int(d["wild_defeated"]),
		"wild_due": bool(d["wild_due"]),
		"rng": int(d["rng"]),
		"over": false,
		"changed": false,
	}
	game["over"] = Rules.is_over(game)
	return game


static func _cells_of(raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != Codes.CELLS:
		return []
	var cells: Array = []
	for v in raw:
		if not _is_whole(v, Codes.EMPTY, Codes.RUBBLE):
			return []
		cells.append(int(v))
	return cells


## Returns normalized giants, or null when anything is malformed or overlapping.
static func _giants_of(raw: Variant, cells: Array) -> Variant:
	if typeof(raw) != TYPE_ARRAY:
		return null
	var out: Array = []
	var taken: Dictionary = {}
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			return null
		var g: Dictionary = item
		if not (_is_whole(g.get("r", null), 0, Giants.LAST_ANCHOR)
				and _is_whole(g.get("c", null), 0, Giants.LAST_ANCHOR)
				and _is_whole(g.get("power", null), 1, MAX_POWER)
				and typeof(g.get("wild", null)) == TYPE_BOOL):
			return null
		var r: int = int(g["r"])
		var c: int = int(g["c"])
		for f in Giants.footprint(r, c):
			if taken.has(f) or int(cells[f]) != Codes.EMPTY:
				return null
			taken[f] = true
		out.append({"r": r, "c": c, "power": int(g["power"]), "wild": bool(g["wild"])})
	return out
