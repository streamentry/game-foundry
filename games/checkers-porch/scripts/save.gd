extends RefCounted
## Save file for Checkers Porch: user://playtest_v1.json as {"version": 1, "state": {...}}.
## Writes are atomic (tmp + rename). Every field read back is validated here or in main's
## _load(); a corrupt or old save never crashes the game.

const PATH := "user://playtest_v1.json"
const SAVE_HISTORY := 200
const MAX_BYTES := 262144


static func write(state: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


## The saved state as a Dictionary (JSON numbers come back as floats; callers validate).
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


static func triple(v: Variant) -> Array:
	if v is Array and (v as Array).size() == 3:
		return [int_in(v[0], 0, 100000, 0), int_in(v[1], 0, 100000, 0), int_in(v[2], 0, 100000, 0)]
	return [0, 0, 0]


static func int_board(v: Variant) -> Array:
	if not v is Array or (v as Array).size() != 32:
		return []
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or x != int(x) or absi(int(x)) > 2:
			return []
		out.append(int(x))
	return out


static func valid_path(v: Variant) -> Array:
	var out: Array = []
	if not v is Array or (v as Array).size() > 32:
		return out
	for x in v:
		if not (x is int or x is float) or x != int(x) or int(x) < 0 or int(x) > 31:
			return []
		out.append(int(x))
	return out


static func valid_history(v: Variant) -> Array:
	var out: Array = []
	if not v is Array or (v as Array).is_empty() or (v as Array).size() > SAVE_HISTORY + 1:
		return out
	for e in v:
		if not e is Dictionary:
			return []
		var b := int_board(e.get("board"))
		var side := int_in(e.get("side"), -1, 1, 0)
		if b.is_empty() or side == 0 or not (e.get("progress") is bool):
			return []
		var st := triple_four(e.get("stats"))
		out.append({"board": b, "side": side, "progress": e["progress"], "stats": st})
	return out


static func triple_four(v: Variant) -> Array:
	if v is Array and (v as Array).size() == 4:
		return [int_in(v[0], 0, 100000, 0), int_in(v[1], 0, 100000, 0),
			int_in(v[2], 0, 100000, 0), int_in(v[3], 0, 100000, 0)]
	return [0, 0, 0, 0]


static func fresh_history(vals: Array, side: int) -> Array:
	return [{"board": vals.duplicate(), "side": side, "progress": false, "stats": [0, 0, 0, 0]}]
