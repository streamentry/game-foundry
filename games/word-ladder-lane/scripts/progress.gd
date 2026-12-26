extends RefCounted
## The journey save: ladder number, unlocked ladders and the words climbed on the open ladder. Leaving a
## ladder half climbed parks that climb ("parked"), and coming back brings it out again.
## Version 1 (1.0, word cards) stored card numbers in "entries". Those cards no longer exist, so such a
## save keeps ladder number and unlocked ladders and its board starts fresh.
const SafeFile = preload("res://scripts/safe_file.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 2
const CARDS_VERSION: int = 1
const FILE_PATH: String = "user://word_ladder_lane_v1.json"


static func fresh() -> Dictionary:
	return {"version": VERSION, "level": 0, "unlocked": 1, "path": [], "parked": {}}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var n := float(value)
	return is_finite(n) and floorf(n) == n and n >= low and n <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if not _whole(data.get("version"), CARDS_VERSION, VERSION) or not _whole(data.get("level"), 0, Factory.COUNT - 1) \
			or not _whole(data.get("unlocked"), 1, Factory.COUNT) or int(data["unlocked"]) < int(data["level"]) + 1:
		return fresh()
	var index := int(data["level"])
	var path: Array = []
	if int(data["version"]) == VERSION and Rules.valid_path(Factory.make(index), data.get("path")):
		path = (data["path"] as Array).duplicate()
	return {"version": VERSION, "level": index, "unlocked": int(data["unlocked"]), "path": path,
		"parked": _valid_parked(data.get("parked"), int(data["unlocked"]))}


static func _valid_parked(raw: Variant, unlocked: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("level"), 0, unlocked - 1):
		return {}
	var index := int(raw["level"])
	var kept: Dictionary = Factory.make(index)
	if not Rules.valid_path(kept, raw.get("path")) or raw["path"].is_empty() or Rules.complete(kept, raw["path"]):
		return {}
	return {"level": index, "path": (raw["path"] as Array).duplicate()}


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(FILE_PATH)) != OK:
		return fresh()
	return validated(parser.data)


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


static func set_level(state: Dictionary, index: int) -> void:
	var goal := clampi(index, 0, Factory.COUNT - 1)
	var from := int(state["level"])
	var parked: Dictionary = state.get("parked", {})
	var path: Array = state["path"]
	var back: bool = not parked.is_empty() and int(parked["level"]) == goal
	state["path"] = (parked["path"] as Array).duplicate() if back else []
	if goal != from and not path.is_empty() and not Rules.complete(Factory.make(from), path):
		state["parked"] = {"level": from, "path": path}
	elif back:
		state["parked"] = {}
	state["level"] = goal


## Climbs to `word`. False, and nothing changes, when the rules refuse it.
static func climb(state: Dictionary, word: String) -> bool:
	var level: Dictionary = Factory.make(int(state["level"]))
	if Rules.check_step(level, state["path"], word) != "":
		return false
	state["path"] = state["path"] + [word]
	if Rules.complete(level, state["path"]):
		state["unlocked"] = maxi(int(state["unlocked"]), mini(Factory.COUNT, int(state["level"]) + 2))
	return true


static func can_advance(state: Dictionary) -> bool:
	return int(state["level"]) + 1 < Factory.COUNT and int(state["unlocked"]) > int(state["level"]) + 1
