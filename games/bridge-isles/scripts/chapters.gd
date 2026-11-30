extends RefCounted
## Themed chapters of ten journey harbors (L9). Levels here are 1-based board numbers
## (harbor 1 is the first journey board). The names read as a journey: one day from first
## light to the last lamp, then the seasons of the year, and home again on the tide.

const SIZE := 10
const NAMES := [
    "First Light",
    "Morning Shore",
    "Spring Tide",
    "Gull Passage",
    "Harbor Lights",
    "Summer Reach",
    "Warm Shallows",
    "Lantern Quay",
    "Long Afternoon",
    "Amber Sound",
    "Autumn Tide",
    "Storm Glass",
    "Fog Bank",
    "Dusk Channel",
    "Late Harvest",
    "Winter Pier",
    "Midwinter Sound",
    "Homeward Tide",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(level: int) -> int:
    return clampi((level - 1) / SIZE, 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(level)]))


## "Chapter 1 of 18 · First Light" for board `level` of `count` boards.
static func line(level: int, count: int) -> String:
    var total: int = int(ceili(float(count) / SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level > 0 and level % SIZE == 0)
