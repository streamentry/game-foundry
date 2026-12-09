extends RefCounted
## Save and load for Stillness Detective, version 2: settings, the open case,
## unlocks, found clues per case, and the first-run flag. Version 1 saves (one
## teahouse case) migrate on load. Corrupt or wrong-typed data falls back to
## defaults field by field; holds in progress are never saved.

const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const Content = preload("res://scripts/case_content.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://stillness_detective_v2.json"
const LEGACY_PATH: String = "user://stillness_detective_v1.json"
const MAX_SEED: int = 2147483647
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


## The default document: nothing played, teahouse open, standard pace.
static func fresh() -> Dictionary:
	var cases: Dictionary = {}
	var order: int = 0
	for spec in Library.all():
		cases[String(spec["id"])] = {"seed": 1000 + order, "revealed": [], "solved": false}
		order += 1
	return {
		"version": VERSION,
		"pace": "standard",
		"text_scale": 1.0,
		"reduce_motion": false,
		"high_contrast": false,
		"sound": true,
		"haptics": true,
		"seen_how_to": false,
		"current": Content.DEFAULT_CASE,
		"unlocked": [Content.DEFAULT_CASE],
		"cases": cases,
	}


## Returns a complete, valid document built from any input.
static func validated(raw: Variant) -> Dictionary:
	var out: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	if _whole(data.get("version"), VERSION, VERSION) == false:
		return out
	if typeof(data.get("pace")) == TYPE_STRING and Rules.normalize_pace(String(data["pace"])) != "":
		out["pace"] = Rules.normalize_pace(String(data["pace"]))
	if _scale_ok(data.get("text_scale")):
		out["text_scale"] = float(data["text_scale"])
	if typeof(data.get("reduce_motion")) == TYPE_BOOL:
		out["reduce_motion"] = data["reduce_motion"]
	if typeof(data.get("high_contrast")) == TYPE_BOOL:
		out["high_contrast"] = data["high_contrast"]
	if typeof(data.get("sound")) == TYPE_BOOL:
		out["sound"] = data["sound"]
	if typeof(data.get("haptics")) == TYPE_BOOL:
		out["haptics"] = data["haptics"]
	if typeof(data.get("seen_how_to")) == TYPE_BOOL:
		out["seen_how_to"] = data["seen_how_to"]
	var cases: Dictionary = out["cases"]
	if typeof(data.get("cases")) == TYPE_DICTIONARY:
		for case_id in cases.keys():
			var entry: Variant = data["cases"].get(case_id)
			if typeof(entry) == TYPE_DICTIONARY:
				cases[case_id] = _clean_entry(entry, case_id)
	out["unlocked"] = _clean_unlocked(data.get("unlocked"), cases)
	var current: Variant = data.get("current")
	if typeof(current) == TYPE_STRING and Library.index_of(String(current)) >= 0 \
			and (out["unlocked"] as Array).has(current):
		out["current"] = current
	return out


## Reads the save file, falling back to a version 1 save, then to fresh().
static func load_saved() -> Dictionary:
	var raw: Variant = _read(FILE_PATH)
	if raw != null:
		return validated(raw)
	var legacy: Variant = _read(LEGACY_PATH)
	if typeof(legacy) == TYPE_DICTIONARY and _whole(legacy.get("version"), 1, 1):
		return validated(migrate_v1(legacy))
	return fresh()


## Version 1 held one case: its seed, pace, found clues and solved flag.
## The first-run overlay was already seen by anyone who had a v1 save.
static func migrate_v1(old: Dictionary) -> Dictionary:
	var document: Dictionary = fresh()
	document["pace"] = old.get("pace", "standard")
	document["seen_how_to"] = true
	document["cases"][Content.DEFAULT_CASE] = {
		"seed": old.get("seed", 1000),
		"revealed": old.get("revealed", []),
		"solved": old.get("solved", false),
	}
	return document


static func save(data: Dictionary) -> bool:
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


## The save entry for one open case state.
static func case_entry(state: Dictionary) -> Dictionary:
	return {
		"seed": int(state["seed"]),
		"revealed": (state["revealed"] as Array).duplicate(),
		"solved": bool(state["solved"]),
	}


## A rules state rebuilt from the document for one case.
static func restore_state(data: Dictionary, case_id: String) -> Dictionary:
	var entry: Dictionary = data["cases"][case_id]
	return Rules.restore_case(int(entry["seed"]), String(data["pace"]), case_id,
		entry["revealed"], bool(entry["solved"]))


static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return null
	return parser.data


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func _scale_ok(value: Variant) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	return TEXT_SCALES.has(float(value))


## Clean entry: seed in range, revealed ids known and unique for this case,
## solved only when every clue is in the notebook.
static func _clean_entry(entry: Dictionary, case_id: String) -> Dictionary:
	var fallback: Dictionary = {"seed": 1000 + Library.index_of(case_id), "revealed": [], "solved": false}
	if not _whole(entry.get("seed"), 0, MAX_SEED):
		return fallback
	var spec: Dictionary = Library.get_case(case_id)
	var clean: Variant = _clean_ids(entry.get("revealed"), spec)
	if clean == null:
		return fallback
	if typeof(entry.get("solved")) != TYPE_BOOL:
		return fallback
	var solved: bool = entry["solved"]
	if solved and (clean as Array).size() != (spec["clues"] as Array).size():
		solved = false
	return {"seed": int(entry["seed"]), "revealed": clean, "solved": solved}


static func _clean_ids(value: Variant, spec: Dictionary) -> Variant:
	if typeof(value) != TYPE_ARRAY:
		return null
	var index: Dictionary = spec["clue_index"]
	var clean: Array = []
	for id in value:
		if typeof(id) != TYPE_STRING or not index.has(id) or clean.has(id):
			return null
		clean.append(id)
	return clean


## Unlocked ids: the first case, every stored unlock, and the case after each solved one.
static func _clean_unlocked(value: Variant, cases: Dictionary) -> Array:
	var out: Array = [Content.DEFAULT_CASE]
	if typeof(value) == TYPE_ARRAY:
		for id in value:
			if typeof(id) == TYPE_STRING and Library.index_of(String(id)) >= 0 and not out.has(id):
				out.append(id)
	for case_id in Library.ids():
		if bool(cases[case_id]["solved"]):
			var next: String = Library.next_id(case_id)
			if next != "" and not out.has(next):
				out.append(next)
	return out
