extends RefCounted
## City map rules, pure and scene-free: which tile state each board shows, which boards a
## chapter lists, how a tile is labelled and whether a tap may jump there.
## The journey save is the only source of truth; browsing the map never writes anything.

const Chapters = preload("res://scripts/chapters.gd")
const TILE_MIN := Vector2(64, 96)


static func chapter_count(count: int) -> int:
    return maxi(1, ceili(float(count) / Chapters.SIZE))


static func clamp_chapter(chapter: int, count: int) -> int:
    return clampi(chapter, 0, chapter_count(count) - 1)


## "solved" when the board is in the solved set (keys are str(index)), "open" when the
## journey has reached it (zero-based index below unlocked), otherwise "locked".
static func tile_state(unlocked: int, solved_keys: Dictionary, index: int) -> String:
    if solved_keys.has(str(index)):
        return "solved"
    if index >= 0 and index < unlocked:
        return "open"
    return "locked"


## A board can be chosen from the map only once the journey has reached it.
static func can_open(index: int, unlocked: int) -> bool:
    return index >= 0 and index < unlocked


static func state_word(state: String) -> String:
    match state:
        "solved":
            return _t("Solved")
        "open":
            return _t("Open")
        "locked":
            return _t("Locked")
    return ""


## Zero-based board indexes of one zero-based chapter; empty when the chapter does not exist.
static func tiles_for_chapter(chapter: int, count: int) -> Array:
    var out: Array = []
    if chapter < 0 or chapter >= chapter_count(count):
        return out
    var first: int = chapter * Chapters.SIZE
    for index in range(first, mini(first + Chapters.SIZE, count)):
        out.append(index)
    return out


## Tile text: the board number on one line and the state word under it.
static func tile_label(index: int, state_word_text: String) -> String:
    return "%d\n%s" % [index + 1, state_word_text]


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
