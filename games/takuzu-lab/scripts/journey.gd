extends RefCounted
## Journey helpers: which fixed levels the player has not solved yet. Pure functions.
## solved_levels() reads the shared milestones file (user://milestones.json) read-only.

const DEFAULT_PATH := "user://milestones.json"


## Lowest level in 1..count that is not in `solved`. `solved` holds 1-based level
## numbers as ints or numeric strings; anything else, or out of range, is ignored.
## Returns 1 when every level is solved or when count is not positive.
static func first_unsolved(solved: Array, count: int) -> int:
    if count <= 0:
        return 1
    var done: Dictionary = {}
    for entry in solved:
        var level: int = 0
        if entry is int:
            level = entry
        elif entry is String and (entry as String).is_valid_int():
            level = int(entry)
        else:
            continue
        if level >= 1 and level <= count:
            done[level] = true
    for level in range(1, count + 1):
        if not done.has(level):
            return level
    return 1


## Numeric keys of the milestones file as ints, sorted ascending. A missing file, bad
## JSON or an unexpected shape gives []. The file is never written.
static func solved_levels(path: String = DEFAULT_PATH) -> Array:
    if not FileAccess.file_exists(path):
        return []
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(path)) != OK:
        return []
    var raw: Variant = json.data
    if typeof(raw) != TYPE_DICTIONARY or not (raw.get("solved") is Array):
        return []
    var seen: Dictionary = {}
    for key in raw["solved"]:
        var text: String = str(key)
        if text.is_valid_int():
            seen[int(text)] = true
    var levels: Array = seen.keys()
    levels.sort()
    return levels
