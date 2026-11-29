extends RefCounted
## Slowstep save file. It stores only the seed, pace, target and event log.
## The walk is rebuilt by replaying the events through the rules, so a corrupt
## or impossible file falls back to a fresh start.

const Painting = preload("res://scripts/painting.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://slowstep_v1.json"


static func fresh() -> Dictionary:
    return {
        "version": VERSION,
        "pace": "normal",
        "seed": 1,
        "target": Rules.DEFAULT_TARGET,
        "events": [],
    }


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


## Returns a cleaned event list, or null when any entry has the wrong shape.
static func _clean_events(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_ARRAY:
        return null
    var cleaned: Array = []
    for entry in raw:
        if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("k")) != TYPE_STRING:
            return null
        var kind: String = entry["k"]
        if kind not in ["s", "a"]:
            return null
        var t: Variant = entry.get("t")
        if typeof(t) not in [TYPE_FLOAT, TYPE_INT]:
            return null
        cleaned.append({"k": kind, "t": float(t)})
    return cleaned


static func validated(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY:
        return fresh()
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return fresh()
    if typeof(data.get("pace")) != TYPE_STRING or data["pace"] not in Rules.PACES:
        return fresh()
    if not _whole(data.get("seed"), 0, Painting.SEED_RANGE - 1):
        return fresh()
    if not _whole(data.get("target"), Rules.MIN_TARGET, Rules.MAX_TARGET):
        return fresh()
    var events: Variant = _clean_events(data.get("events"))
    if typeof(events) != TYPE_ARRAY:
        return fresh()
    var cleaned: Dictionary = {
        "version": VERSION,
        "pace": data["pace"],
        "seed": int(data["seed"]),
        "target": int(data["target"]),
        "events": events,
    }
    if to_state(cleaned).is_empty():
        return fresh()
    return cleaned


static func to_state(data: Dictionary) -> Dictionary:
    return Rules.replay(int(data["seed"]), str(data["pace"]), int(data["target"]), data["events"])


static func data_from_state(state: Dictionary) -> Dictionary:
    var events: Array = state["events"]
    return {
        "version": VERSION,
        "pace": str(state["pace"]),
        "seed": int(state["seed"]),
        "target": int(state["target"]),
        "events": events.duplicate(true),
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
    file.store_string(JSON.stringify(data))
    file.flush()
    file.close()
    if FileAccess.file_exists(FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH))
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
        ProjectSettings.globalize_path(FILE_PATH)) == OK
