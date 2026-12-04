extends RefCounted
## Herbarium pages: one page per finished journey chapter (ten boards). A page is pressed
## only when every board in that chapter is in the shared Milestones record. Pure except
## for a read-only load of the milestones file.

const Factory = preload("res://scripts/pattern_factory.gd")
const Milestones = preload("res://scripts/milestones.gd")
const PAGE_SIZE: int = 10


## One bool per chapter: true when every board of that chapter is solved.
static func pages(solved_keys: Array, count: int) -> Array:
    var known: Dictionary = {}
    for key in solved_keys:
        known[str(key)] = true
    var result: Array = []
    var page_total: int = ceili(float(count) / float(PAGE_SIZE))
    for page in range(page_total):
        var first: int = page * PAGE_SIZE
        var last: int = mini(first + PAGE_SIZE - 1, count - 1)
        var full: bool = true
        for i in range(first, last + 1):
            if not known.has(str(i)):
                full = false
                break
        result.append(full)
    return result


## Solved board keys as strings. Never writes the milestones file.
static func load_solved() -> Array:
    if not FileAccess.file_exists(Milestones.PATH):
        return []
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(Milestones.PATH)) != OK:
        return []
    var raw: Variant = json.data
    if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("solved")) != TYPE_ARRAY:
        return []
    var keys: Array = []
    for key in raw["solved"]:
        keys.append(str(key))
    return keys


static func pressed_count(page_flags: Array) -> int:
    var total: int = 0
    for flag in page_flags:
        if flag:
            total += 1
    return total


static func text(page_flags: Array) -> String:
    return str(TranslationServer.translate("Herbarium: %d of %d pages pressed.")) % [pressed_count(page_flags), page_flags.size()]


## The typical (non-odd) flower of a chapter's first board: the motif a pressed page shows.
static func motif_for(chapter: int) -> Dictionary:
    var board: Dictionary = Factory.make(chapter * PAGE_SIZE)
    var cards: Array = board["cards"]
    return cards[1 if board["answer"] == 0 else 0]
