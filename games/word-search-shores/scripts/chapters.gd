extends RefCounted
## Chapters of the journey (L9): every ten boards form one chapter, named for a
## stretch of shore. The names follow one walk along the coast from first light
## to a starlit night, so they read in order. Board numbers are 1-based.
const SIZE := 10
const NAMES := [
    "Driftwood Edge", "Low Tide Flats", "Sandbar Walk", "Gull Point",
    "Shell Ridge", "Kelp Cove", "Reef Passage", "Lighthouse Bend",
    "Rocky Inlet", "Salt Meadow", "Noon Shallows", "Sunlit Harbor",
    "Breakwater Row", "Sea Fog Bank", "Evening Tide", "Dunes at Dusk",
    "Moonrise Beach", "Starlit Shore",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(board: int) -> int:
    return clampi((maxi(board, 1) - 1) / SIZE, 0, NAMES.size() - 1)


## Translated chapter name (the table holds the English names).
static func name_of(board: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(board)]))


## "Chapter 2 of 18 · Low Tide Flats" for board 11 of 180.
static func line(board: int, count: int) -> String:
    var total: int = int(ceil(float(count) / SIZE))
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(board) + 1, total, name_of(board)]


## True for the last board of each chapter (10, 20, ...) and for the final board.
static func is_last_in_chapter(board: int, count: int) -> bool:
    return board % SIZE == 0 or board == count
