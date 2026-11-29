extends RefCounted
## Themed chapters of ten journey boards (QA checklist L9). Board numbers are 1-based:
## board 1 is the first board. Names follow a day and season journey through the harbor.
const SIZE := 10
const NAMES := [
	"Pine Shavings",
	"Oak Bench",
	"Sanded Edges",
	"Maple Blocks",
	"Workshop Morning",
	"Cedar Shelf",
	"Walnut Grain",
	"Birch Panels",
	"Varnish Day",
	"Ash Handles",
	"Cherry Drawer",
	"Beech Blocks",
	"Chestnut Box",
	"Elm Table",
	"Lamplit Bench",
	"Teak Inlay",
	"Evening Polish",
	"Finished Chest",
]


## Zero-based chapter index for a 1-based board number.
static func index_of(board: int) -> int:
	return int(floor(float(maxi(board - 1, 0)) / SIZE))


static func name_of(board: int) -> String:
	return str(TranslationServer.translate(NAMES[clampi(index_of(board), 0, NAMES.size() - 1)]))


## "Chapter 2 of 18 · Harbor Lights" for board 11 of 180.
static func line(board: int, count: int) -> String:
	var total: int = int(ceil(float(count) / SIZE))
	return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(board) + 1, total, name_of(board)]


## True for boards 10, 20, ... and for the last board of the journey.
static func is_last_in_chapter(board: int, count: int) -> bool:
	return board == count or (board > 0 and board % SIZE == 0)
