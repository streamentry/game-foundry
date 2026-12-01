extends RefCounted
## Themed chapters of ten journey puzzles (L9). Levels here are 1-based board numbers
## (puzzle 1 is the first journey board). The names follow one warm evening into the cold
## months and back toward spring, so the journey reads as a season passing by the stove.

const SIZE := 10
const NAMES := [
    "Kindling Hour",
    "Supper Table",
    "Lamp Lighting",
    "Cold Doorstep",
    "Frost Window",
    "Thawing Yard",
    "Spring Kettle",
    "Orchard Morning",
    "Long Daylight",
    "Harvest Table",
    "Apple Cellar",
    "First Frost",
    "Homeward Hearth",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(level: int) -> int:
    return clampi((level - 1) / SIZE, 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
    return _t(NAMES[index_of(level)])


## "Chapter 1 of 13 · Kindling Hour" for board `level` of `count` boards.
static func line(level: int, count: int) -> String:
    var total: int = int(ceili(float(count) / SIZE))
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, total, name_of(level)]


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level > 0 and level % SIZE == 0)
