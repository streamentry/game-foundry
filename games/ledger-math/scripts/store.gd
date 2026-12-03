extends RefCounted
## Save file I/O and field cleaning for Ledger. Stateless: main.gd owns the state and
## calls these to read and write it.

const SAVE := "user://playtest_v1.json"


static func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


## The saved state dictionary, or {} for a first run or an unreadable file.
static func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 1048576:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary):
		return {}
	return v["state"]


## Integer field from JSON (numbers load as floats). Anything else gives fallback.
static func int_field(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v)):
		var i := int(v)
		if i >= lo and i <= hi:
			return i
	return fallback


## A saved page reference {key, kind, difficulty, seed}, or {} when malformed.
static func clean_page(v: Variant) -> Dictionary:
	if not v is Dictionary or not v.has("key") or not v["key"] is String:
		return {}
	var kind: Variant = v.get("kind", "practice")
	var d := int_field(v.get("difficulty", -1), 0, 2, -1)
	var seed_value := int_field(v.get("seed", -1), 0, 1000000000, -1)
	if d < 0 or seed_value < 0 or v["key"].length() > 64:
		return {}
	return {"key": v["key"], "kind": "daily" if kind == "daily" else "practice", "difficulty": d, "seed": seed_value}
