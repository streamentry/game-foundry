extends RefCounted
## Themed chapters of ten journey boards each (QA L9): a journey along paths and places
## through the seasons. `level` is the 0-based journey index (state["level"]); the board
## shown to the player is level + 1.
const SIZE := 10
const NAMES := [
    "First Trail", "Riverside Path", "Hedge Lane", "Winter Bridge", "Orchard Road",
    "Summer Ferry", "Lantern Way", "Harbor Route", "Stone Stile", "Moonlit Track",
    "Long Way Home",
]


static func chapter_count(count: int) -> int:
    return int(ceil(float(count) / float(SIZE)))


static func index_of(level: int) -> int:
    return int(floor(float(level) / float(SIZE)))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func name_of(level: int) -> String:
    return _t(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)])


static func line(level: int, count: int) -> String:
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, chapter_count(count), name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
    return (level + 1) % SIZE == 0 or level == count - 1
