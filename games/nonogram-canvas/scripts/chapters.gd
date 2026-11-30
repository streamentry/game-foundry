extends RefCounted
## Themed chapters of ten journey boards (QA checklist L9). A chapter follows one picture
## from its first strokes to the full picture, so the journey reads as a route.
## `level` is the 0-based journey index (the game's state["level"]); `count` is the
## number of journey boards.

const SIZE := 10
const NAMES := [
    "First Strokes",
    "Soft Outline",
    "Harbor Shapes",
    "Garden Rows",
    "Market Stalls",
    "Bridge Shadows",
    "Autumn Fields",
    "Lantern Rooms",
    "Winter Trees",
    "Night Rivers",
    "Silver Moon",
    "Quiet Canvas",
    "Full Picture",
]


## Number of chapters needed for `count` boards.
static func chapter_count(count: int) -> int:
    return int(ceil(float(count) / float(SIZE)))


## Zero-based chapter index for a journey level.
static func index_of(level: int) -> int:
    return int(floor(float(level) / float(SIZE)))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func name_of(level: int) -> String:
    return _t(NAMES[mini(index_of(level), NAMES.size() - 1)])


## "Chapter 2 of 11 · Morning Glass" for a journey level.
static func line(level: int, count: int) -> String:
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, chapter_count(count), name_of(level)]


## True for the tenth board of a chapter and for the last board of the journey.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return (level + 1) % SIZE == 0 or level == count - 1
