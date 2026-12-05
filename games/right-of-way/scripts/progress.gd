extends RefCounted
## Local, offline, versioned save with strict validation. Corrupt or tampered data
## starts a fresh game; a valid best score survives when only the game is bad.
## top_tier is the highest vehicle tier ever reached on this device (the garage).
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://right-of-way_v1.json"
## What load_report lost: nothing, only the game (best kept), or everything.
const RESET_NONE: String = ""
const RESET_GAME: String = "game"
const RESET_ALL: String = "all"


static func new_seed() -> int:
	return randi()


static func fresh() -> Dictionary:
	var game: Dictionary = Rules.new_game(new_seed())
	return {"version": VERSION, "best": 0, "game": game, "top_tier": max_tier(game["cells"])}


## Returns a new save record holding this game, with best raised if the score beats it
## and top_tier raised if this board holds a higher vehicle. Never lowers either.
static func record(data: Dictionary, game: Dictionary) -> Dictionary:
	var best: int = maxi(int(data.get("best", 0)), int(game["score"]))
	var top: int = maxi(_top_of(data), max_tier(game["cells"]))
	return {"version": VERSION, "best": best, "game": game.duplicate(true), "top_tier": top}


## Highest vehicle tier on a board (vehicles only). 0 when there are no vehicles.
static func max_tier(cells: Array) -> int:
	var top: int = 0
	for c in cells:
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var tile: Dictionary = c
		if str(tile.get("kind")) == "vehicle":
			top = maxi(top, _int(tile.get("tier")))
	return top


static func validated(raw: Variant) -> Dictionary:
	return validated_report(raw)["data"]


## Like validated, and says what was lost: {data, reset} with reset one of RESET_*.
static func validated_report(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return _report(fresh(), RESET_ALL)
	var data: Dictionary = raw
	if _int(data.get("version")) != VERSION:
		return _report(fresh(), RESET_ALL)
	var best: int = _int(data.get("best"))
	if best < 0 or best > Rules.COUNTER_MAX:
		return _report(fresh(), RESET_ALL)
	var game: Dictionary = _game(data.get("game"))
	var reset: String = RESET_NONE
	if game.is_empty():
		game = Rules.new_game(new_seed())
		reset = RESET_GAME
	var record_data: Dictionary = {
		"version": VERSION, "best": best, "game": game, "top_tier": _loaded_top(data.get("top_tier"), game),
	}
	return _report(record_data, reset)


## Loads the save and reports what, if anything, could not be read.
## A missing file is a first launch, so nothing is reported lost.
static func load_report() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return _report(fresh(), RESET_NONE)
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return _report(fresh(), RESET_ALL)
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return _report(fresh(), RESET_ALL)
	return validated_report(parser.data)


static func load_saved() -> Dictionary:
	return load_report()["data"]


## Atomic write: temp file first, then rename over the save.
static func save(data: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func _report(data: Dictionary, reset: String) -> Dictionary:
	return {"data": data, "reset": reset}


## A saved top_tier that is in range is kept (a valid record survives a bad game);
## otherwise it is derived. Either way it is never below the loaded board's tier.
static func _loaded_top(raw: Variant, game: Dictionary) -> int:
	var floor_top: int = max_tier(game["cells"])
	var top: int = _int(raw)
	if top < 0 or top > Rules.TIER_MAX:
		return floor_top
	return maxi(top, floor_top)


## Top tier of a record in memory; falls back to the board it holds for older records.
static func _top_of(data: Dictionary) -> int:
	var top: int = _int(data.get("top_tier"))
	if top >= 0 and top <= Rules.TIER_MAX:
		return top
	var old: Variant = data.get("game")
	if typeof(old) == TYPE_DICTIONARY:
		var old_game: Dictionary = old
		if typeof(old_game.get("cells")) == TYPE_ARRAY:
			return max_tier(old_game["cells"])
	return 0


## Normalizes JSON numbers to ints. Anything non-integral becomes -1, which fails validation.
static func _game(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	var raw_cells: Variant = d.get("cells")
	var raw_blocked: Variant = d.get("blocked")
	if typeof(raw_cells) != TYPE_ARRAY or typeof(raw_blocked) != TYPE_ARRAY:
		return {}
	var cells: Array = []
	for c in raw_cells:
		cells.append(_tile(c))
	var blocked: Array = []
	for b in raw_blocked:
		blocked.append(_int(b))
	var out: Dictionary = {
		"version": _int(d.get("version")), "cells": cells, "roundabout": _int(d.get("roundabout")),
		"score": _int(d.get("score")), "moves": _int(d.get("moves")), "rng": _int(d.get("rng")),
		"over": d.get("over"), "changed": d.get("changed"), "blocked": blocked,
	}
	return out if Rules.valid_state(out) else {}


static func _tile(c: Variant) -> Variant:
	if c == null:
		return null
	if typeof(c) != TYPE_DICTIONARY:
		return c
	var t: Dictionary = c
	return {"kind": str(t.get("kind")), "tier": _int(t.get("tier")), "axis": str(t.get("axis"))}


static func _int(value: Variant) -> int:
	if typeof(value) == TYPE_INT:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		var f: float = value
		if is_finite(f) and floorf(f) == f and absf(f) < 4.0e9:
			return int(f)
	return -1
