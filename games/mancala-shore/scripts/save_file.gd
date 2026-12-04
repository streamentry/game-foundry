extends RefCounted
## Save file for Mancala Shore: version-1 JSON at user://playtest_v1.json, written
## atomically (tmp file, then rename). Reads normalise whole-number floats; the game
## validates every field it loads.

const SAVE := "user://playtest_v1.json"


static func write(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


## JSON parses every number as a float, so whole numbers are normalised here first.
static func read() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 65536:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var v: Variant = parser.data
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	var s: Dictionary = v["state"]
	for k in ["turn", "stones", "next_stones", "opponent", "next_opponent", "preview", "coach", "moves", "best_capture", "extra_turns"]:
		if (s.get(k) is float) and s[k] == int(s[k]):
			s[k] = int(s[k])
	if s.get("board") is Array:
		s["board"] = _whole(s["board"])
	if s.get("history") is Array:
		for e in s["history"]:
			if e is Dictionary:
				if e.get("moves") is float and e["moves"] == int(e["moves"]):
					e["moves"] = int(e["moves"])
				if e.get("board") is Array:
					e["board"] = _whole(e["board"])
	return s


static func _whole(a: Array) -> Array:
	var fixed: Array = []
	for x in a:
		fixed.append(int(x) if (x is float and x == int(x)) else x)
	return fixed
