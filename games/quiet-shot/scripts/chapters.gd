extends RefCounted
## Themed chapters of ten journey boards (L9). Boards are numbered from 1 here.
## Names follow one day from first light to the last light of winter, so the journey reads as places and times.

const SIZE := 10
const NAMES := [
	"Dawn Ridge",
	"Morning Bay",
	"Harbor Light",
	"Salt Pier",
	"Noon Terrace",
	"Sunlit Quay",
	"Afternoon Cove",
	"Golden Field",
	"Tidal Flats",
	"Sunset Point",
	"Amber Dusk",
	"Evening Reach",
	"Lantern Shore",
	"Moonrise Bay",
	"Starlit Pier",
	"Midnight Dune",
	"Frost Hollow",
	"Winter Quay",
	"Snow Lantern",
	"Last Light",
]


## Zero-based chapter for a one-based board number.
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
