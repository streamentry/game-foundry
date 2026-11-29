extends RefCounted
## Themed chapters of ten journey rounds (QA checklist L9). Each chapter is a stretch of
## one day in the grove, so the journey reads as a walk from dawn to night.
## Helpers take the 1-based round number shown to players (1 .. count).

const SIZE := 10
const NAMES := [
	"Dawn Grove", "Morning Glade", "Birch Hollow", "Summer Canopy",
	"Golden Hour", "Autumn Woods", "Late Harvest", "Evening Glen",
	"Quiet Night",
]


static func index_of(level: int) -> int:
	return clampi((level - 1) / SIZE, 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
	return str(TranslationServer.translate(NAMES[index_of(level)]))


static func line(level: int, count: int) -> String:
	return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, _chapter_count(count), name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
	return level == count or (level > 0 and level % SIZE == 0)


static func _chapter_count(count: int) -> int:
	return int(ceil(float(count) / float(SIZE)))
