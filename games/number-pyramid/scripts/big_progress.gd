extends RefCounted
## Save for the Big pyramids: what the player wrote on each board, which boards are solved, and where they were.
## Pure functions return new dictionaries; only load_saved(), save() and clear_all() touch the disk.

const Rules = preload("res://scripts/big_rules.gd")
const Factory = preload("res://scripts/big_factory.gd")
const SafeFile = preload("res://scripts/safe_file.gd")

const PATH := "user://big_pyramids_v1.json"
const VERSION := 1


static func fresh() -> Dictionary:
    return {"version": VERSION, "board": 0, "entries": {}, "solved": []}


## Keeps every part that is valid and drops the rest. Never crashes on odd types, NaN or huge numbers.
static func validated(raw: Variant) -> Dictionary:
    if typeof(raw) != TYPE_DICTIONARY or _int_of(raw.get("version")) != VERSION:
        return fresh()
    var state := fresh()
    var board := _int_of(raw.get("board"))
    if board >= 0 and board < Factory.COUNT:
        state["board"] = board
    var saved: Variant = raw.get("entries", {})
    if typeof(saved) == TYPE_DICTIONARY:
        for key in saved:
            var index := _key_of(key)
            if index < 0 or index >= Factory.COUNT or str(index) != str(key):
                continue
            var level := Factory.make(index)
            if Rules.valid_entries(level, saved[key]):
                state["entries"][str(index)] = _ints(saved[key])
    var solved: Array = []
    var listed: Variant = raw.get("solved", [])
    if typeof(listed) == TYPE_ARRAY:
        for item in listed:
            var index := _int_of(item)
            if index >= 0 and index < Factory.COUNT and not solved.has(index):
                solved.append(index)
    # Solved once is solved for good, also while the board is played again; finished stones count
    # even if the list was damaged.
    for key in state["entries"]:
        if not solved.has(int(key)) and _solved_in(state, int(key)):
            solved.append(int(key))
    solved.sort()
    state["solved"] = solved
    return state


## True when the saved stones of a board complete it.
static func _solved_in(state: Dictionary, index: int) -> bool:
    var key := str(index)
    return state["entries"].has(key) and Rules.complete(Factory.make(index), state["entries"][key])


## Whole numbers only: a float such as 3.0 from JSON is accepted, NaN and fractions are not.
static func _int_of(v: Variant) -> int:
    if typeof(v) not in [TYPE_INT, TYPE_FLOAT]:
        return -1
    var f := float(v)
    if not is_finite(f) or floorf(f) != f or absf(f) > 1.0e9:
        return -1
    return int(f)


## Keys of the entries dictionary are strings such as "12"; anything else is -1.
static func _key_of(key: Variant) -> int:
    var text := str(key)
    return int(text) if text.is_valid_int() else -1


static func _ints(raw: Variant) -> Array:
    var out: Array = []
    for v in raw:
        out.append(int(v))
    return out


static func load_saved() -> Dictionary:
    if not FileAccess.file_exists(PATH):
        return fresh()
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
        return fresh()
    return validated(json.data)


static func save(state: Dictionary) -> bool:
    return SafeFile.write_text(PATH, JSON.stringify(validated(state)))


## What the player has written on this board, or the clues alone when nothing is saved yet.
static func entries_for(state: Dictionary, board: int) -> Array:
    var key := str(board)
    if state.get("entries", {}).has(key):
        return state["entries"][key].duplicate()
    return Rules.blank(Factory.make(board))


## A new state with these stones for the board. Marks the board solved when its stones complete it.
## Invalid stones return an unchanged copy. Solved boards are never unmarked.
static func with_entries(state: Dictionary, board: int, entries: Array) -> Dictionary:
    var next := validated(state)
    if board < 0 or board >= Factory.COUNT or not Rules.valid_entries(Factory.make(board), entries):
        return next
    next["entries"][str(board)] = _ints(entries)
    if Rules.complete(Factory.make(board), entries) and not next["solved"].has(board):
        next["solved"].append(board)
        next["solved"].sort()
    return next


static func is_solved(state: Dictionary, board: int) -> bool:
    return state.get("solved", []).has(board)


## The first unsolved board after `after`, wrapping round; -1 when every board is solved.
static func next_open(state: Dictionary, after: int) -> int:
    for k in range(1, Factory.COUNT + 1):
        var board := (after + k) % Factory.COUNT
        if not is_solved(state, board):
            return board
    return -1


## Test helper and "start again": remove the save file.
static func clear_all() -> void:
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
