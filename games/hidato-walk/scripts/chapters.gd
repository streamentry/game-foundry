extends RefCounted
## Themed chapters of ten journey boards (QA checklist L9). Each chapter is a stretch of
## one day or one season, so the journey reads as a walk through places and times.
## Helpers take the 1-based board number shown to players (1 .. count).

const SIZE := 10
const NAMES := [
	"Morning Shore", "Spring Orchard", "Willow River", "Summer Meadow",
	"Lantern Hill", "Harbor Lights", "Late Summer", "Autumn Lane",
	"Copper Dusk", "Evening Walk", "Winter Pier", "Frost Garden",
	"Starlit Road",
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
