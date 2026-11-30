extends RefCounted
## Chapters of the journey (L9). Boards are numbered from 1 here (board 1 is the
## first journey board). Each chapter is ten boards; the names follow a lane of
## roads, tracks and paths, from a village lane to the beacon at the end of the road.

const SIZE := 10
const NAMES := [
    "Cart Track",
    "Mill Road",
    "Orchard Lane",
    "Stile Path",
    "Brook Walk",
    "Chalk Ridge",
    "Bridle Way",
    "Lantern Lane",
    "Harbor Road",
    "Gull Point",
    "Ferry Lane",
    "Quarry Path",
    "Hilltop Road",
    "Fern Lane",
    "Old Turnpike",
    "Moor Track",
    "Beacon Hill",
    "Castle Lane",
    "Lighthouse Road",
    "Dawn Ridge",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(board: int) -> int:
    return clampi(floori(float(board - 1) / SIZE), 0, NAMES.size() - 1)


## Translated chapter name (the table holds the English names).
static func name_of(board: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(board)]))


## "Chapter 1 of 20 · Cart Track" for board 1 of 200.
static func line(board: int, count: int) -> String:
    var total: int = ceili(float(count) / float(SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(board) + 1, total, name_of(board)]


## True on the last board of each chapter (boards 10, 20, ...) and on the last board overall.
static func is_last_in_chapter(board: int, count: int) -> bool:
    return board == count or (board > 0 and board % SIZE == 0)
