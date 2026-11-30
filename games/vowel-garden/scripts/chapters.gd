extends RefCounted
## Chapters of the journey (L9). Boards are numbered from 1 here (board 1 is the
## first journey board). Each chapter is ten boards; the names follow a walk through
## a garden from the first seed row to the winter bed.

const SIZE := 10
const NAMES := [
    "Seed Row",
    "Early Bloom",
    "Spring Path",
    "Warm Lawn",
    "Long Daylight",
    "Summer Hedge",
    "Harvest Lane",
    "Orchard Walk",
    "Autumn Gate",
    "Fallen Leaves",
    "First Frost",
    "Winter Bed",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(board: int) -> int:
    return clampi(floori(float(board - 1) / SIZE), 0, NAMES.size() - 1)


static func name_of(board: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(board)]))


## "Chapter 1 of 12 · Seed Row" for board 1 of 120.
static func line(board: int, count: int) -> String:
    var total: int = ceili(float(count) / float(SIZE))
    var format: String = str(TranslationServer.translate("Chapter %d of %d · %s"))
    return format % [index_of(board) + 1, total, name_of(board)]


## True on the last board of each chapter (boards 10, 20, ...) and on the last board overall.
static func is_last_in_chapter(board: int, count: int) -> bool:
    return board == count or (board > 0 and board % SIZE == 0)
