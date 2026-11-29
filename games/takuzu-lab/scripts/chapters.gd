extends RefCounted
## Themed chapters of ten journey levels (QA checklist L9). Level numbers are 1-based:
## level 1 is the first level. Names follow a day-long journey, from morning to dawn.
const SIZE: int = 10
const NAMES: Array = [
    "First Morning",
    "Cool Slate",
    "Paper Light",
    "Coral Hour",
    "Low Tide",
    "Harbor Noon",
    "Pale Afternoon",
    "Long Shadows",
    "Amber Dusk",
    "Night Slate",
    "Frost Window",
    "Quiet Dawn",
]


## Zero-based chapter index for a 1-based level number.
static func index_of(level: int) -> int:
    return int(floor(float(maxi(level - 1, 0)) / SIZE))


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)]))


## "Chapter 2 of 12 · Cool Slate" for level 11 of 120.
static func line(level: int, count: int) -> String:
    var total: int = int(ceil(float(count) / SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for levels 10, 20, ... and for the last level of the journey.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level > 0 and level % SIZE == 0)
