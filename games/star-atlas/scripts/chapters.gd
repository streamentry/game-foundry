extends RefCounted
## Themed chapters of ten journey rounds (QA checklist L9). Round numbers are 1-based:
## round 1 is the first round. Names follow a night-sky journey from dusk to dawn.
const SIZE: int = 10
const NAMES: Array = [
    "First Star",
    "Dusk Ridge",
    "Moonrise Field",
    "Long Meridian",
    "Autumn Sky",
    "Frost Pasture",
    "Polar Watch",
    "Comet Lane",
    "Midnight Shore",
    "Dawn Harbor",
]


## Zero-based chapter index for a 1-based round number.
static func index_of(board: int) -> int:
    return int(floor(float(maxi(board - 1, 0)) / SIZE))


static func name_of(board: int) -> String:
    return str(TranslationServer.translate(NAMES[clampi(index_of(board), 0, NAMES.size() - 1)]))


## "Chapter 2 of 10 · Dusk Ridge" for round 11 of 100.
static func line(board: int, count: int) -> String:
    var total: int = int(ceil(float(count) / SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(board) + 1, total, name_of(board)]


## True for rounds 10, 20, ... and for the last round of the journey.
static func is_last_in_chapter(board: int, count: int) -> bool:
    return board == count or (board > 0 and board % SIZE == 0)
