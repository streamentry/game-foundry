extends RefCounted
## Chapters of ten journey boards each (QA checklist L9). Boards are numbered from 1.
## Each chapter is a stretch of one day in the terrace, so the journey reads as a route.
const SIZE := 10
const NAMES := [
    "Dawn Terrace", "Morning Orchard", "Noon Garden", "Afternoon Lane", "Golden Hour",
    "Harbor Lights", "Evening Veranda", "Lantern Dusk", "Starlit Walk", "Midnight Hearth",
]


## Zero-based chapter for a one-based board number.
static func index_of(level: int) -> int:
    return maxi(level - 1, 0) / SIZE


static func name_of(level: int) -> String:
    return _t(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)])


## Label for a journey board, e.g. "Chapter 2 of 10 · Morning Orchard".
static func line(level: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, total, name_of(level)]


## True for the last board of each chapter (boards 10, 20, ...) and for the last board overall.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level % SIZE == 0 or level == count


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
