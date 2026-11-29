extends RefCounted
## Themed chapters of ten journey boards each (QA L9): a day along the shore, from morning
## to the last light. `level` is the 0-based journey index (state["level"]); the board
## shown to the player is level + 1.
const SIZE := 10
const NAMES := [
    "Morning Bay", "Tidewater Reach", "Gull Shore", "Sunlit Shallows", "Foggy Strand",
    "Harbor Lanterns", "Evening Lagoon", "Moonrise Cove", "Winter Quay", "Lighthouse Bend",
]


static func chapter_count(count: int) -> int:
    return int(ceil(float(count) / float(SIZE)))


static func index_of(level: int) -> int:
    return int(floor(float(level) / float(SIZE)))


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)]))


static func line(level: int, count: int) -> String:
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, chapter_count(count), name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
    return (level + 1) % SIZE == 0 or level == count - 1
