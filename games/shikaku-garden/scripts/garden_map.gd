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
## "current" until it is finished, then "solved".
static func tile_state(index: int, unlocked: int, level: int, level_complete: bool) -> String:
    if index == level:
        return "solved" if level_complete else "current"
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
static func chapter_tiles(chapter: int, count: int, unlocked: int, level: int, level_complete: bool) -> Array:
    var out: Array = []
    var first: int = chapter * Chapters.SIZE
    for index in range(first, mini(first + Chapters.SIZE, count)):
        var state: String = tile_state(index, unlocked, level, level_complete)
        out.append({"index": index, "number": index + 1, "state": state, "word": state_word(state)})
    return out
