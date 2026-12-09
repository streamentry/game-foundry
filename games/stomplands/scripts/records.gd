extends RefCounted
## Lifetime city records, kept on device in their own file beside the save and
## settings. Records only grow: every update takes the larger value, so undoing a
## move (update with the arguments swapped) never lowers a record.

const Codes = preload("res://scripts/codes.gd")
const Giants = preload("res://scripts/giants.gd")

const FILE_PATH: String = "user://stomplands_records.json"
const MAX_NUMBER: int = 1000000000
## A first Giant hatch counts as reaching the top tier, even if no tower stands.
const HATCH_TIER: int = Codes.MAX_TIER
## Records only announce a first tower at this tier or higher.
const BROKEN_MIN_TIER: int = 3


static func defaults() -> Dictionary:
	return {"top_tier": 0, "hatched": 0, "wilds_defeated": 0, "games_finished": 0}


## Each field keeps its own value when whole and in range, else falls back alone.
static func validated(raw: Variant) -> Dictionary:
	var out: Dictionary = defaults()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	for key in out.keys():
		var high: int = Codes.MAX_TIER if key == "top_tier" else MAX_NUMBER
		if _is_whole(data.get(key, null), 0, high):
			out[key] = int(data[key])
	return out


## Returns a new record. Inputs are never changed.
static func update(records: Dictionary, before: Dictionary, after: Dictionary) -> Dictionary:
	var out: Dictionary = validated(records)
	var tier: int = maxi(int(out["top_tier"]), _highest_tier(after))
	var hatched_now: bool = not _has_player(before) and _has_player(after)
	if hatched_now:
		out["hatched"] = int(out["hatched"]) + 1
		tier = maxi(tier, HATCH_TIER)
	out["top_tier"] = mini(tier, Codes.MAX_TIER)
	var defeated: int = int(after.get("wild_defeated", 0)) - int(before.get("wild_defeated", 0))
	out["wilds_defeated"] = int(out["wilds_defeated"]) + maxi(0, defeated)
	if bool(after.get("over", false)) and not bool(before.get("over", false)):
		out["games_finished"] = int(out["games_finished"]) + 1
	return validated(out)


## A calm one-line note for a newly reached tower-class tier, or "".
static func broken(old: Dictionary, new: Dictionary) -> String:
	var old_tier: int = int(validated(old)["top_tier"])
	var new_tier: int = int(validated(new)["top_tier"])
	if new_tier > old_tier and new_tier >= BROKEN_MIN_TIER:
		return "New record: first %s." % Codes.NAMES[new_tier]
	return ""


static func summary(rec: Dictionary) -> String:
	var data: Dictionary = validated(rec)
	var top: int = int(data["top_tier"])
	var tallest: String = Codes.NAMES[top] if top > 0 else "none yet"
	return "Tallest building: %s\nGiants hatched: %d\nWild Giants defeated: %d\nGames finished: %d" % [
		tallest,
		int(data["hatched"]),
		int(data["wilds_defeated"]),
		int(data["games_finished"]),
	]


static func load_records() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return defaults()
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return defaults()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return defaults()
	return validated(parser.data)


## Writes atomically: temp file first, then rename over the real records file.
static func save_records(rec: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(validated(rec)))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func _highest_tier(st: Dictionary) -> int:
	var best: int = 0
	var cells: Array = st.get("cells", [])
	for code in cells:
		var tier: int = int(code)
		if Codes.is_building(tier) and tier > best:
			best = tier
	return best


static func _has_player(st: Dictionary) -> bool:
	if not st.has("giants"):
		return false
	return Giants.player_index(st) >= 0


static func _is_whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)
