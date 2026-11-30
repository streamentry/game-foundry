extends RefCounted
## Local, offline, versioned save with atomic writes and strict validation.
## Corrupt or tampered data never crashes: a bad game becomes a fresh game,
## and a bad best score becomes 0. Undo history is not saved.

const Rules = preload("res://scripts/rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://twin-frames_v1.json"
const MAX_BEST: int = 1000000000
## Text size options offered in the UI (100%, 125%, 150%).
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


## Returns {best:int, reduce_motion:bool, text_scale:float, state:Dictionary}.
static func load_saved(seed_value: int) -> Dictionary:
    if not FileAccess.file_exists(FILE_PATH):
        return validated(null, seed_value)
    var file := FileAccess.open(FILE_PATH, FileAccess.READ)
    if file == null:
        return validated(null, seed_value)
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return validated(null, seed_value)
    return validated(parser.data, seed_value)


## Pure validation of already-parsed data. Used by load_saved and by tests.
static func validated(raw: Variant, seed_value: int) -> Dictionary:
    var result: Dictionary = {"best": 0, "reduce_motion": false, "text_scale": 1.0, "state": Rules.new_game(seed_value)}
    if typeof(raw) != TYPE_DICTIONARY:
        return result
    var data: Dictionary = raw
    if not _whole(data.get("version"), VERSION, VERSION):
        return result
    if _whole(data.get("best"), 0, MAX_BEST):
        result["best"] = int(data["best"])
    result["reduce_motion"] = typeof(data.get("reduce_motion")) == TYPE_BOOL and bool(data["reduce_motion"])
    result["text_scale"] = valid_scale(data.get("text_scale"))
    var restored: Variant = _restore_game(data.get("game"))
    if restored != null:
        result["state"] = restored
    return result


## Only the three offered sizes survive; anything else (missing, odd) is 100%.
static func valid_scale(raw: Variant) -> float:
    if typeof(raw) not in [TYPE_INT, TYPE_FLOAT]:
        return 1.0
    for option in TEXT_SCALES:
        if is_equal_approx(float(raw), float(option)):
            return float(option)
    return 1.0


static func save(best: int, reduce_motion: bool, state: Dictionary, text_scale: float = 1.0) -> bool:
    var data: Dictionary = {
        "version": VERSION,
        "best": clampi(best, 0, MAX_BEST),
        "reduce_motion": reduce_motion,
        "text_scale": valid_scale(text_scale),
        "game": Rules.persistable(state),
    }
    var temp: String = FILE_PATH + ".tmp"
    var file := FileAccess.open(temp, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(data))
    file.flush()
    file.close()
    return _replace(temp)


static func _replace(temp: String) -> bool:
    var from_path: String = ProjectSettings.globalize_path(temp)
    var to_path: String = ProjectSettings.globalize_path(FILE_PATH)
    if DirAccess.rename_absolute(from_path, to_path) == OK:
        return true
    if FileAccess.file_exists(FILE_PATH):
        DirAccess.remove_absolute(to_path)
    return DirAccess.rename_absolute(from_path, to_path) == OK


static func _restore_game(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_DICTIONARY:
        return null
    var src: Dictionary = raw
    var core: Dictionary = {}
    for key in ["a", "b"]:
        var cells: Variant = _int_cells(src.get(key))
        if cells == null:
            return null
        core[key] = cells
    if not _whole(src.get("rng"), 1, Rules.RNG_MASK):
        return null
    if not _whole(src.get("score"), 0, 2147483647) or not _whole(src.get("moves"), 0, 2147483647):
        return null
    if not _whole(src.get("next_frame"), 0, 1):
        return null
    core["rng"] = int(src["rng"])
    core["score"] = int(src["score"])
    core["moves"] = int(src["moves"])
    core["next_frame"] = int(src["next_frame"])
    core["changed"] = false
    if not Rules.valid_state(core):
        return null
    return Rules.restore(core)


static func _int_cells(raw: Variant) -> Variant:
    if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != Rules.CELLS:
        return null
    var cells: Array = []
    for v in raw:
        if not _whole(v, 0, Rules.MAX_TIER):
            return null
        cells.append(int(v))
    return cells


static func _whole(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
        return false
    var n: float = float(value)
    return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)
