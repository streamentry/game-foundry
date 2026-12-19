extends RefCounted
## Save file for Reversi Table: user://playtest_v1.json as {"version": 1, "state": {...}}.
## Writes are atomic (tmp + rename). parse() validates every field: JSON numbers come back as
## floats, so each one is range-checked here. Anything malformed returns {} and the game starts
## fresh; nothing in this file can crash the game.

const PATH := "user://playtest_v1.json"
const SAVE_HISTORY := 80
const MAX_BYTES := 262144
const MODES := ["neighbour", "two"]


static func write(state: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


## The saved state as a Dictionary (unvalidated; pass it to parse()).
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	return v["state"]


## An integer inside [lo, hi], or the fallback for anything else (including out of range).
static func int_in(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if (v is int or v is float) and v == int(v) and int(v) >= lo and int(v) <= hi:
		return int(v)
	return fallback


static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## Sixty-four cells, each -1, 0 or 1. Returns [] for anything else.
static func cells(v: Variant) -> Array:
	if not v is Array or (v as Array).size() != 64:
		return []
	var out: Array = []
	for x in v:
		out.append(int_in(x, -1, 1, 9))
		if out[out.size() - 1] == 9:
			return []
	return out


## Each entry: {board, side, last}. Returns [] unless every entry is well formed.
static func valid_history(v: Variant) -> Array:
	if not v is Array or (v as Array).is_empty() or (v as Array).size() > SAVE_HISTORY + 1:
		return []
	var out: Array = []
	for e in v:
		if not e is Dictionary:
			return []
		var b := cells(e.get("board"))
		var side := int_in(e.get("side"), -1, 1, 9)
		var last := int_in(e.get("last"), -1, 63, -2)
		if b.is_empty() or side == 9 or last == -2:
			return []
		out.append({"board": b, "side": side, "last": last})
	return out


## Validated game state, or {} when the save is unusable. Keys: board, side, history, mode,
## next_mode, level, next_level, coach_step, legal_dots, flip_arrows, reduced_motion.
static func parse(s: Dictionary) -> Dictionary:
	if s.is_empty():
		return {}
	var hist := valid_history(s.get("history"))
	if hist.is_empty():
		return {}
	var last: Dictionary = hist[hist.size() - 1]
	var board: Array = last["board"]
	if cells(s.get("board")) != board or int_in(s.get("side_to_move"), -1, 1, 9) != last["side"]:
		return {}
	var settings: Dictionary = s["settings"] if s.get("settings") is Dictionary else {}
	return {
		"board": board,
		"side": int(last["side"]),
		"history": hist,
		"mode": _mode(s.get("mode")),
		"next_mode": _mode(s.get("next_mode")),
		"level": int_in(s.get("level"), 0, 2, 0),
		"next_level": int_in(s.get("next_level"), 0, 2, 0),
		"coach_step": int_in(s.get("coach_step"), 0, 3, 0),
		"legal_dots": bool_of(settings.get("legal_dots"), true),
		"flip_arrows": bool_of(settings.get("flip_arrows"), true),
		"reduced_motion": bool_of(settings.get("reduced_motion"), false),
	}


static func _mode(v: Variant) -> String:
	return v if v is String and MODES.has(v) else "neighbour"
