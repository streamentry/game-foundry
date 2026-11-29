extends RefCounted
## Local, offline, versioned save with strict validation. Corrupt or tampered data
## starts a fresh game; a valid best score survives when only the game is bad.
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://right-of-way_v1.json"


static func new_seed() -> int:
	return randi()


static func fresh() -> Dictionary:
	return {"version": VERSION, "best": 0, "game": Rules.new_game(new_seed())}


## Returns a new save record holding this game, with best raised if the score beats it.
static func record(data: Dictionary, game: Dictionary) -> Dictionary:
	var best: int = maxi(int(data.get("best", 0)), int(game["score"]))
	return {"version": VERSION, "best": best, "game": game.duplicate(true)}


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if _int(data.get("version")) != VERSION:
		return fresh()
	var best: int = _int(data.get("best"))
	if best < 0 or best > Rules.COUNTER_MAX:
		return fresh()
	var game: Dictionary = _game(data.get("game"))
	if game.is_empty():
		return {"version": VERSION, "best": best, "game": Rules.new_game(new_seed())}
	return {"version": VERSION, "best": best, "game": game}


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return fresh()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh()
	return validated(parser.data)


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
