extends RefCounted
## Saves small per-player facts: pace choice, run count, wins and best distance.

const Rules = preload("res://scripts/river_rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://empty-boat_v1.json"
const PACES: Array = ["slow", "normal"]
const MAX_COUNT: int = 1000000


static func fresh() -> Dictionary:
    return {"version": VERSION, "pace": "normal", "runs": 0, "wins": 0, "best_dist": 0.0}


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func _number(value: Variant, low: float, high: float) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and v >= low and v <= high


## Returns a clean dictionary, or fresh() when anything is missing or wrong-typed.
static func validated(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY:
        return fresh()
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return fresh()
    if not PACES.has(data.get("pace")):
        return fresh()
    if not _whole(data.get("runs"), 0, MAX_COUNT):
        return fresh()
    if not _whole(data.get("wins"), 0, MAX_COUNT):
        return fresh()
    if not _number(data.get("best_dist"), 0.0, Rules.LENGTH):
        return fresh()
    return {
        "version": VERSION,
        "pace": String(data["pace"]),
        "runs": int(data["runs"]),
        "wins": int(data["wins"]),
        "best_dist": float(data["best_dist"]),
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
