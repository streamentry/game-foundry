extends RefCounted
## Chapters of ten journey levels each (QA checklist L9). Levels are numbered from 1.
## Each chapter is a stretch of one day and one season, so the journey reads as a route.
const SIZE := 10
const NAMES := [
    "First Light", "Morning Yard", "Market Street", "Quiet Workshop", "Noon Meadow",
    "Orchard Road", "Riverside", "Lighthouse Bend", "Afternoon Hills", "Late Harvest",
    "Autumn Lane", "First Frost", "Winter Garden", "Snow Hollow", "Early Dusk",
    "Lantern Walk", "Moonlit Shore", "Starfield", "Midnight Dock", "Dawn Again",
]


## Zero-based chapter for a one-based level number.
static func index_of(level: int) -> int:
    return maxi(level - 1, 0) / SIZE


static func name_of(level: int) -> String:
    return _t(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)])


## Label for a journey level, e.g. "Chapter 2 of 20 · Morning Yard".
static func line(level: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, total, name_of(level)]


## True for the last level of each chapter (levels 10, 20, ...) and for the last level overall.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level % SIZE == 0 or level == count


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
