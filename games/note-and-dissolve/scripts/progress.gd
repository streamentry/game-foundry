extends RefCounted
## Saves only device preferences and counters. A session is never saved: it
## always starts again from its seed, so reloading cannot change the thoughts.

const Rules = preload("res://scripts/note_rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://note_and_dissolve_v1.json"
const MAX_COUNT: int = 1000000
const FIRST_SEED: int = 1001
const MAX_SEED: int = 2000000000


static func fresh() -> Dictionary:
    return {
        "version": VERSION,
        "pace": Rules.PACE_NORMAL,
        "next_seed": FIRST_SEED,
        "sessions_started": 0,
        "sessions_cleared": 0,
    }


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= low and v <= high


## Returns a clean copy of well-typed data, or fresh() for anything else.
static func validated(raw: Variant) -> Dictionary:
    var fallback: Dictionary = fresh()
    if typeof(raw) != TYPE_DICTIONARY:
        return fallback
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return fallback
    if not _whole(data.get("pace"), Rules.PACE_SLOW, Rules.PACE_NORMAL):
        return fallback
    if not _whole(data.get("next_seed"), 1, MAX_SEED):
        return fallback
    if not _whole(data.get("sessions_started"), 0, MAX_COUNT):
        return fallback
    if not _whole(data.get("sessions_cleared"), 0, MAX_COUNT):
        return fallback
    var started: int = int(data["sessions_started"])
    var cleared: int = int(data["sessions_cleared"])
    if cleared > started:
        return fallback
    return {
        "version": VERSION,
        "pace": int(data["pace"]),
        "next_seed": int(data["next_seed"]),
        "sessions_started": started,
        "sessions_cleared": cleared,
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
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
        ProjectSettings.globalize_path(FILE_PATH)) == OK


## Returns the seed for the next session and advances the counters.
static func take_seed(data: Dictionary) -> int:
    var seed_value: int = int(data["next_seed"])
    data["next_seed"] = FIRST_SEED if seed_value >= MAX_SEED else seed_value + 1
    data["sessions_started"] = mini(MAX_COUNT, int(data["sessions_started"]) + 1)
    return seed_value


static func record_clear(data: Dictionary) -> void:
    data["sessions_cleared"] = mini(MAX_COUNT, int(data["sessions_cleared"]) + 1)
