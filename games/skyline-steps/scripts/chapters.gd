extends RefCounted
## Themed chapters of ten journey boards each (QA checklist L9). Boards are numbered from 1.
## The names follow one city day, from first light through the night, so each chapter reads as a stage of a journey.

const SIZE := 10
const NAMES := [
    "First Light", "Tram Line", "Market Street", "Noon Plaza", "Bridge Steps",
    "Harbour Quay", "Lantern Quarter", "Evening Terrace", "Night Tower", "City Lights",
]


## Zero-based chapter for a 1-based board number.
static func index_of(level: int) -> int:
    return clampi(floori(float(level - 1) / SIZE), 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(level)]))


## "Chapter 1 of 10 · First Light" for a board in a game of `count` boards.
static func line(level: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for the last board of each chapter (10, 20, ...) and for the final board of the game.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level % SIZE == 0 and level < count)
