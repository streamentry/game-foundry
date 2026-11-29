extends RefCounted
## Saves which guests have been revealed across nights, plus night count and pace.

const Data = preload("res://scripts/guests.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://difficult_guest_v1.json"
const PACES: Array = ["slow", "normal"]
const MAX_NIGHTS: int = 100000


static func fresh() -> Dictionary:
    return {"version": VERSION, "revealed": {}, "nights": 0, "pace": "normal"}


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
    var fallback: Dictionary = fresh()
    if typeof(raw) != TYPE_DICTIONARY:
        return fallback
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return fallback
    if not _whole(data.get("nights"), 0, MAX_NIGHTS):
        return fallback
    if typeof(data.get("revealed")) != TYPE_DICTIONARY:
        return fallback
    if typeof(data.get("pace")) != TYPE_STRING or not PACES.has(data["pace"]):
        return fallback
    var clean: Dictionary = {}
    var raw_revealed: Dictionary = data["revealed"]
    for key in raw_revealed:
        var flag: Variant = raw_revealed[key]
        if typeof(key) == TYPE_STRING and Data.IDS.has(key) and typeof(flag) == TYPE_BOOL and bool(flag):
            clean[key] = true
    return {"version": VERSION, "revealed": clean, "nights": int(data["nights"]), "pace": String(data["pace"])}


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
