extends RefCounted
## Garden map rules, pure and scene-free: which tile shows each garden as solved, here,
## open or locked, which chapter the map starts on, and whether a tap may jump there.
## The journey save is the only source of truth; browsing never writes anything.

const Chapters = preload("res://scripts/chapters.gd")


static func chapter_count(count: int) -> int:
    return maxi(1, ceili(float(count) / Chapters.SIZE))


static func clamp_chapter(chapter: int, count: int) -> int:
    return clampi(chapter, 0, chapter_count(count) - 1)


## A garden can be opened once the journey has unlocked it (zero-based index).
static func can_enter(index: int, unlocked: int) -> bool:
    return index >= 0 and index < unlocked


## Gardens before the newest unlocked pair were finished. The current garden reads as
## "current" until it is finished, then "solved". `finished` (zero-based index -> true)
## marks gardens known to be solved from the saved milestones; it never unlocks a garden.
static func tile_state(index: int, unlocked: int, level: int, level_complete: bool, finished: Dictionary = {}) -> String:
    if index == level:
        return "solved" if level_complete else "current"
    if finished.has(index) and index < unlocked:
        return "solved"
    if index < unlocked - 1:
        return "solved"
    if index < unlocked:
        return "open"
    return "locked"


static func state_word(state: String) -> String:
    match state:
        "solved":
            return str(TranslationServer.translate("Solved"))
        "current":
            return str(TranslationServer.translate("Here"))
        "open":
            return str(TranslationServer.translate("Open"))
        "locked":
            return str(TranslationServer.translate("Locked"))
    return ""


## One entry per garden in a zero-based chapter: {index, number (1-based), state, word}.
static func chapter_tiles(chapter: int, count: int, unlocked: int, level: int, level_complete: bool, finished: Dictionary = {}) -> Array:
    var out: Array = []
    var first: int = chapter * Chapters.SIZE
    for index in range(first, mini(first + Chapters.SIZE, count)):
        var state: String = tile_state(index, unlocked, level, level_complete, finished)
        out.append({"index": index, "number": index + 1, "state": state, "word": state_word(state)})
    return out


## Zero-based garden indexes solved in the saved milestones ({"solved": ["0", "17"]}).
## Only plain integers in 0..count-1 are kept; anything else is ignored.
static func finished_from(raw: Variant, count: int) -> Dictionary:
    var out := {}
    if typeof(raw) != TYPE_DICTIONARY:
        return out
    var solved: Variant = raw.get("solved")
    if typeof(solved) != TYPE_ARRAY:
        return out
    for key in solved:
        if typeof(key) != TYPE_STRING:
            continue
        var text := str(key)
        if not text.is_valid_int() or text != str(text.to_int()):
            continue
        var index := text.to_int()
        if index >= 0 and index < count:
            out[index] = true
    return out


## Reads the milestones file at `path`; {} when it is missing or not valid JSON.
static func load_finished(path: String, count: int) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(path)) != OK:
        return {}
    return finished_from(json.data, count)
