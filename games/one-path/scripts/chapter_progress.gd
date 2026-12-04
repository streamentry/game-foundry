extends RefCounted
## Read-only chapter progress for the journey trail strip. Reads the milestones file that
## Milestones writes (keys are 0-based level indexes); never writes it. Levels are 1-based.

const Chapters = preload("res://scripts/chapters.gd")
const PATH := "user://milestones.json"


## Set of solved key strings. Missing, corrupt or unexpected files give an empty set.
static func solved_keys(path: String = PATH) -> Dictionary:
    var keys: Dictionary = {}
    if not FileAccess.file_exists(path):
        return keys
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(path)) != OK:
        return keys
    var raw: Variant = json.data
    if typeof(raw) != TYPE_DICTIONARY:
        return keys
    var solved_raw: Variant = (raw as Dictionary).get("solved", null)
    if typeof(solved_raw) != TYPE_ARRAY:
        return keys
    for item in solved_raw:
        keys[str(item)] = true
    return keys


## One mark per board in the chapter containing `level1`, in puzzle order.
static func chapter_marks(level1: int, count: int, solved: Dictionary) -> Array:
    var marks: Array = []
    if count <= 0:
        return marks
    var first: int = Chapters.index_of(level1) * Chapters.SIZE + 1
    var last: int = mini(first + Chapters.SIZE - 1, count)
    for number in range(first, last + 1):
        marks.append({
            "number": number,
            "solved": solved.has(str(number - 1)),
            "current": number == level1,
        })
    return marks


## Count of solved boards in the chapter containing `level1`: [solved, total].
static func _tally(level1: int, count: int, solved: Dictionary) -> Array:
    var done: int = 0
    var marks: Array = chapter_marks(level1, count, solved)
    for mark in marks:
        if mark["solved"]:
            done += 1
    return [done, marks.size()]


## Short label for the chapter heading, e.g. "4 of 10 solved".
static func count_text(level1: int, count: int, solved: Dictionary) -> String:
    var tally: Array = _tally(level1, count, solved)
    return str(TranslationServer.translate("%d of %d solved")) % tally


## Accessibility summary, e.g. "4 of 10 solved in Winter Crossing".
static func summary(level1: int, count: int, solved: Dictionary) -> String:
    var tally: Array = _tally(level1, count, solved)
    return str(TranslationServer.translate("%d of %d solved in %s")) % [tally[0], tally[1], Chapters.name_of(level1)]
