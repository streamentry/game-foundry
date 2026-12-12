extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## Local-only versioned save. Fixed clues cannot be overwritten.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://hidato_walk_v1.json"
const BACKUP_PATH: String = FILE_PATH + ".bak"
## True when the last load_saved() used the backup copy because the main save was unusable.
static var recovered_from_backup: bool = false

static func fresh() -> Dictionary:
    return {"version": VERSION, "level": 0, "unlocked": 1,
        "entries": Rules.blank(Factory.make(0)), "boards": {}}

static func _integer(value: Variant, low: int, high: int) -> bool:
    if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
        return false
    var v: float = float(value)
    return is_finite(v) and floorf(v) == v and v >= float(low) and v <= float(high)

static func validated(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY:
        return fresh()
    var state: Dictionary = raw
    if not _integer(state.get("version", null), VERSION, VERSION) or \
            not _integer(state.get("level", null), 0, Factory.COUNT - 1) or \
            not _integer(state.get("unlocked", null), 1, Factory.COUNT):
        return fresh()
    var index: int = int(state["level"])
    if not Rules.valid_entries(Factory.make(index), state.get("entries", null)):
        return fresh()
    var entries: Array = []
    for value in state["entries"]:
        entries.append(int(value))
    state["version"] = VERSION
    state["level"] = index
    state["unlocked"] = int(state["unlocked"])
    state["entries"] = entries
    state["boards"] = _stored_boards(state.get("boards", null))
    return state

## Keeps only well-formed remembered boards: canonical index keys, valid entries,
## and boards with at least one placed number. Anything else is dropped silently.
static func _stored_boards(raw: Variant) -> Dictionary:
    var boards: Dictionary = {}
    if typeof(raw) != TYPE_DICTIONARY:
        return boards
    for key in raw:
        var text: String = str(key)
        if not text.is_valid_int() or str(int(text)) != text:
            continue
        var index: int = int(text)
        if index < 0 or index >= Factory.COUNT:
            continue
        var level: Dictionary = Factory.make(index)
        var value: Variant = raw[key]
        if not Rules.valid_entries(level, value):
            continue
        var entries: Array = []
        for cell in value:
            entries.append(int(cell))
        if entries == Rules.blank(level):
            continue
        boards[text] = entries
    return boards

## Strict check: the same rules validated() applies, but never substitutes fresh().
static func is_valid_save(raw: Variant) -> bool:
    if typeof(raw) != TYPE_DICTIONARY:
        return false
    var state: Dictionary = raw
    if not _integer(state.get("version", null), VERSION, VERSION) or \
            not _integer(state.get("level", null), 0, Factory.COUNT - 1) or \
            not _integer(state.get("unlocked", null), 1, Factory.COUNT):
        return false
    var level: Dictionary = Factory.make(int(state["level"]))
    return Rules.valid_entries(level, state.get("entries", null))

## The validated state stored at `path`, or {} when it is missing, unreadable or not a valid save.
static func _read_valid(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return {}
    if not is_valid_save(parser.data):
        return {}
    return validated(parser.data)

static func load_saved() -> Dictionary:
    recovered_from_backup = false
    var main: Dictionary = _read_valid(FILE_PATH)
    if not main.is_empty():
        return main
    var backup: Dictionary = _read_valid(BACKUP_PATH)
    if not backup.is_empty():
        recovered_from_backup = true
        return backup
    return fresh()

## Writes the new save to a temporary file, keeps the previous valid main save as the
## backup, then renames the temporary file over the main save. Returns true only when the
## new main file was written.
static func save(state: Dictionary) -> bool:
    var temporary: String = FILE_PATH + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(state))
    file.flush()
    file.close()
    if not SafeFile.verified(temporary, JSON.stringify(state)):
        return false
    if not _read_valid(FILE_PATH).is_empty():
        DirAccess.copy_absolute(ProjectSettings.globalize_path(FILE_PATH),
            ProjectSettings.globalize_path(BACKUP_PATH))
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
        ProjectSettings.globalize_path(FILE_PATH)) == OK

## Switches boards and keeps work: the board being left is remembered in "boards"
## (or forgotten when blank), and the board entered is restored from there if present.
static func set_level(state: Dictionary, index: int) -> void:
    if typeof(state.get("boards", null)) != TYPE_DICTIONARY:
        state["boards"] = {}
    var boards: Dictionary = state["boards"]
    var old_index: int = int(state["level"])
    if state["entries"] == Rules.blank(Factory.make(old_index)):
        boards.erase(str(old_index))
    else:
        boards[str(old_index)] = (state["entries"] as Array).duplicate()
    state["level"] = clampi(index, 0, Factory.COUNT - 1)
    var new_index: int = int(state["level"])
    var stored: Variant = boards.get(str(new_index), null)
    if typeof(stored) == TYPE_ARRAY:
        state["entries"] = (stored as Array).duplicate()
    else:
        state["entries"] = Rules.blank(Factory.make(new_index))

## True when the journey board at `index` has work that set_level would restore.
static func remembered(state: Dictionary, index: int) -> bool:
    var boards: Variant = state.get("boards", null)
    if typeof(boards) != TYPE_DICTIONARY or not boards.has(str(index)):
        return false
    var stored: Variant = boards[str(index)]
    return typeof(stored) == TYPE_ARRAY and stored != Rules.blank(Factory.make(index))

static func update(state: Dictionary, index: int, new_value: int) -> bool:
    var board: Dictionary = Factory.make(int(state["level"]))
    var fixed: Array = Rules.blank(board)
    if index < 0 or index >= fixed.size() or new_value < 0 or new_value > fixed.size():
        return false
    if int(fixed[index]) != 0:
        return false
    state["entries"][index] = new_value
    if Rules.complete(board, state["entries"]):
        state["unlocked"] = maxi(int(state["unlocked"]),
            mini(Factory.COUNT, int(state["level"]) + 2))
    return true

static func can_advance(state: Dictionary) -> bool:
    return int(state["level"]) + 1 < Factory.COUNT and \
        int(state["unlocked"]) > int(state["level"]) + 1
