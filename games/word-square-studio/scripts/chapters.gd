extends RefCounted
## Chapters of the journey (L9): every ten boards form one chapter, named for a
## stage in the life of a studio. The names run from a blank page through drafts,
## printing and finishing to a gallery opening, so they read in order. Board
## numbers are 1-based. Chapter 9 holds the change to 4x4 squares at board 82.
const SIZE := 10
const NAMES := [
    "Blank Page", "Pencil Sketches", "Ink Drafts", "Letterpress Room",
    "Type Drawers", "Margin Notes", "Proof Sheets", "Light Table",
    "Wider Canvas", "Tile Wall", "Mosaic Floor", "Easel Row",
    "Loom Room", "Glaze Shelf", "Print Run", "Framing Bench",
    "Catalogue Desk", "Opening Night", "Gallery Wall",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(board: int) -> int:
    return clampi((maxi(board, 1) - 1) / SIZE, 0, NAMES.size() - 1)


## Translated chapter name (the table holds the English names).
static func name_of(board: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(board)]))


## "Chapter 2 of 19 · Pencil Sketches" for board 11 of 190.
static func line(board: int, count: int) -> String:
    var total: int = int(ceil(float(count) / SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(board) + 1, total, name_of(board)]


## True for the last board of each chapter (10, 20, ...) and for the final board.
static func is_last_in_chapter(board: int, count: int) -> bool:
    return board % SIZE == 0 or board == count
