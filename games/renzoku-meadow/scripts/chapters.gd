extends RefCounted
## Themed chapters of ten journey puzzles (L9). Puzzles are numbered from 1 here.
## Names follow a meadow through the seasons, so the journey reads as places and times.

const SIZE := 10
const NAMES := [
	"Meadow Morning",
	"Dew on the Grass",
	"Clover Field",
	"Wild Poppies",
	"Hay Harvest",
	"Long Afternoon",
	"Olive Grove",
	"Dragonfly Pond",
	"Late Summer",
	"Golden Stubble",
	"Autumn Orchard",
	"First Frost",
]


## Zero-based chapter for a one-based puzzle number.
static func index_of(level: int) -> int:
	var chapter := (maxi(level, 1) - 1) / SIZE
	return clampi(chapter, 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
	return _t(NAMES[index_of(level)])


static func line(level: int, count: int) -> String:
	var total := ceili(float(count) / float(SIZE))
	return _t("Chapter %d of %d · %s") % [index_of(level) + 1, total, name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
	return level == count or (level > 0 and level % SIZE == 0)

static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
