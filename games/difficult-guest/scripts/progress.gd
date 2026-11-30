extends RefCounted
## Save file: reveals, regulars' memory across nights, night and guest, the mid-visit run,
## settings and the early-exit streak. Any corrupt or wrong-typed field falls back to its default.
## Version 1 saves (the first prototype) are migrated, not discarded.

const Data = preload("res://scripts/guests.gd")
const Rules = preload("res://scripts/guest_rules.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://difficult_guest_save.json"
const PACES: Array = ["slow", "normal"]
const TEXT_PERCENTS: Array = [100, 125, 150]
const MAX_STREAK: int = 999
const MAX_TEA: int = 999999
const MAX_REPLY: int = 400


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"revealed": {},
		"memory": {},
		"streak": 0,
		"night": 1,
		"nights_done": 0,
		"pace": "normal",
		"text_percent": 100,
		"reduce_motion": false,
		"seen_intro": false,
		"run": null,
	}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if not _whole(data.get("version"), 1, VERSION):
		return fresh()
	if int(data["version"]) == 1:
		return _migrate_v1(data)
	var clean: Dictionary = fresh()
	clean["revealed"] = _clean_revealed(data.get("revealed"))
	clean["memory"] = _clean_memory(data.get("memory"))
	if _whole(data.get("streak"), 0, MAX_STREAK):
		clean["streak"] = int(data["streak"])
	if _whole(data.get("night"), 1, Data.night_count()):
		clean["night"] = int(data["night"])
	if _whole(data.get("nights_done"), 0, Data.night_count()):
		clean["nights_done"] = int(data["nights_done"])
	if typeof(data.get("pace")) == TYPE_STRING and PACES.has(data["pace"]):
		clean["pace"] = String(data["pace"])
	if _whole(data.get("text_percent"), 100, 150) and TEXT_PERCENTS.has(int(data["text_percent"])):
		clean["text_percent"] = int(data["text_percent"])
	if typeof(data.get("reduce_motion")) == TYPE_BOOL:
		clean["reduce_motion"] = bool(data["reduce_motion"])
	if typeof(data.get("seen_intro")) == TYPE_BOOL:
		clean["seen_intro"] = bool(data["seen_intro"])
	clean["run"] = _clean_run(data.get("run"), int(clean["night"]))
	return clean


static func _migrate_v1(data: Dictionary) -> Dictionary:
	var clean: Dictionary = fresh()
	if typeof(data.get("revealed")) == TYPE_DICTIONARY:
		clean["revealed"] = _clean_revealed(data["revealed"])
	if _whole(data.get("nights"), 0, 100000):
		clean["nights_done"] = mini(int(data["nights"]), Data.night_count())
	if typeof(data.get("pace")) == TYPE_STRING and PACES.has(data["pace"]):
		clean["pace"] = String(data["pace"])
	clean["night"] = mini(int(clean["nights_done"]) + 1, Data.night_count())
	return clean


static func _clean_revealed(raw: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return clean
	var source: Dictionary = raw
	for key in source:
		var flag: Variant = source[key]
		if typeof(key) == TYPE_STRING and Data.unique_ids().has(key) and typeof(flag) == TYPE_BOOL and bool(flag):
			clean[key] = true
	return clean


static func _clean_memory(raw: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return clean
	var source: Dictionary = raw
	for key in source:
		var outcome: Variant = source[key]
		if typeof(key) == TYPE_STRING and Data.unique_ids().has(key) and typeof(outcome) == TYPE_STRING \
				and Rules.OUTCOMES.has(outcome):
			clean[key] = String(outcome)
	return clean


static func _clean_run(raw: Variant, night_setting: int) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var run: Dictionary = raw
	if not _whole(run.get("night"), 1, Data.night_count()):
		return null
	if not _whole(run.get("index"), 0, 5) or not _whole(run.get("openness"), -20, 20):
		return null
	if not _whole(run.get("beats"), 0, Rules.MAX_BEATS) or not _whole(run.get("calm"), 0, Rules.CALM_MAX):
		return null
	if not _whole(run.get("tea"), 0, MAX_TEA):
		return null
	var phase: Variant = run.get("phase")
	var node: Variant = run.get("node")
	var outcome: Variant = run.get("outcome")
	var note: Variant = run.get("note")
	if typeof(phase) != TYPE_STRING or typeof(node) != TYPE_STRING or typeof(outcome) != TYPE_STRING or typeof(note) != TYPE_STRING:
		return null
	if not ["talking", "done"].has(phase) or not (outcome == "" or Rules.OUTCOMES.has(outcome)):
		return null
	## The echo of the last reply is optional: older saves lack it and a wrong type is dropped, never rejecting the run.
	var last_reply: String = ""
	if typeof(run.get("last_reply")) == TYPE_STRING:
		last_reply = String(run["last_reply"]).substr(0, MAX_REPLY)
	return {
		"last_reply": last_reply,
		"night": int(run["night"]),
		"index": int(run["index"]),
		"phase": String(phase),
		"node": String(node),
		"openness": int(run["openness"]),
		"beats": int(run["beats"]),
		"calm": int(run["calm"]),
		"outcome": String(outcome),
		"tea": int(run["tea"]),
		"note": String(note),
		"ledger": run.get("ledger", []),
	}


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


static func save(data: Dictionary) -> bool:
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(validated(data)))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK
