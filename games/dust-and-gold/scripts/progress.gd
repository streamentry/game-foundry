extends RefCounted
## Saves total banked progress, the palette choice and the current garden
## to user://dust_and_gold_v1.json. Corrupt or wrong-typed data falls back to fresh().

const Rules = preload("res://scripts/dust_rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://dust_and_gold_v1.json"
const START_SEED: int = 20261129


static func fresh() -> Dictionary:
    return {
        "version": VERSION,
        "total_banked": 0,
        "sweeps": 0,
        "palette": 0,
        "board": Rules.new_board(START_SEED),
    }


static func validated(raw: Variant) -> Dictionary:
    var fallback: Dictionary = fresh()
    if typeof(raw) != TYPE_DICTIONARY:
        return fallback
    var data: Dictionary = raw
    if not Rules.is_whole(data.get("version")) or int(data["version"]) != VERSION:
        return fallback
    if not Rules.is_whole(data.get("total_banked")) or int(data["total_banked"]) < 0:
        return fallback
    if not Rules.is_whole(data.get("sweeps")) or int(data["sweeps"]) < 0:
        return fallback
    if not Rules.is_whole(data.get("palette")):
        return fallback
    var palette: int = int(data["palette"])
    if palette < 0 or palette >= Rules.PALETTE_UNLOCKS.size():
        return fallback
    if not Rules.valid_board(data.get("board")):
        return fallback
    return {
        "version": VERSION,
        "total_banked": int(data["total_banked"]),
        "sweeps": int(data["sweeps"]),
        "palette": palette,
        "board": Rules.canonical(data["board"]),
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


## Adds a sweep's banked value and replaces the garden. Negative banks are ignored.
static func record_sweep(data: Dictionary, banked: int, next_board: Dictionary) -> void:
    data["total_banked"] = int(data["total_banked"]) + maxi(banked, 0)
    data["sweeps"] = int(data["sweeps"]) + 1
    data["board"] = next_board
