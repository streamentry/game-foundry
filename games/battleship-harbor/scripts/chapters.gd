extends RefCounted
## Themed chapters of ten journey boards (QA checklist L9). A chapter is a stretch of the
## journey named after a place, a season or a time of day, so the player feels the
## journey move on. Levels are 0-based (board 1 is level 0). Today's board has no chapter.

const SIZE := 10
const NAMES := [
	"Dawn Harbor",
	"Morning Shore",
	"Tide Pools",
	"Breakwater Walk",
	"Salt Wind",
	"Summer Quay",
	"Noon Anchorage",
	"Open Water",
	"Fog Bank",
	"Gray Channel",
	"Autumn Dock",
	"Rain on Slate",
	"Harbor Lights",
	"Late Tide",
	"Winter Pier",
]


## Chapter number (0-based) that holds a level.
static func index_of(level: int) -> int:
	return floori(level / float(SIZE))


static func name_of(level: int) -> String:
	return str(TranslationServer.translate(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)]))


## Number of chapters for a journey of `count` boards.
static func chapter_count(count: int) -> int:
	return ceili(count / float(SIZE))


## "Chapter 2 of 15 · Morning Shore" for a level in a journey of `count` boards.
static func line(level: int, count: int) -> String:
	return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, chapter_count(count), name_of(level)]


## True for the last board of a chapter: every tenth board, and the final board.
static func is_last_in_chapter(level: int, count: int) -> bool:
	return (level + 1) % SIZE == 0 or level == count - 1
