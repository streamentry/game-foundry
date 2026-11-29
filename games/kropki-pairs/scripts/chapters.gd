extends RefCounted
## Themed chapters of ten journey puzzles each (L9). The names read as a journey through
## one day and one year: a morning, a harbour and a snowfall. Today's board is not in a chapter.

const SIZE := 10
const NAMES := [
    "Early Dew", "Quiet Harbor", "Second Tide", "Open Meadow", "High Summer",
    "Harvest Road", "Long Dusk", "Starlit Lane", "Hearth Night", "Frost Line",
    "Snow Hour", "Thaw Morning",
]


## Chapter index (0-based) for a 1-based journey puzzle number.
static func index_of(level: int) -> int:
    return maxi(level - 1, 0) / SIZE


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[mini(index_of(level), NAMES.size() - 1)]))


## Label for a journey puzzle, e.g. "Chapter 2 of 12 · Quiet Harbor".
static func line(level: int, count: int) -> String:
    var total: int = (count + SIZE - 1) / SIZE
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for the tenth puzzle of a chapter and for the final puzzle of the journey.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level > 0 and (level % SIZE == 0 or level == count)
