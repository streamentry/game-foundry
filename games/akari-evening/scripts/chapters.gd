extends RefCounted
## Journey chapters (QA pass 2, L9): every ten journey boards form one chapter with a place
## or time-of-day name, in the order of one evening from morning to night.
##
## Every helper takes a 1-based board number (the number shown as "PUZZLE n OF COUNT").
const SIZE := 10
const NAMES := [
	"First Lamp", "Porch Light", "Lane Lamps", "Window Glow", "Market Lanterns",
	"Supper Hour", "Reading Light", "Late Candles", "Moonlit Roofs", "Midnight Glow",
]


## Chapter count for a board count: ceil(count / SIZE).
static func chapter_count(count: int) -> int:
	return (count + SIZE - 1) / SIZE


## 0-based chapter index for a 1-based board number.
static func index_of(level: int) -> int:
	return (maxi(level, 1) - 1) / SIZE


static func name_of(level: int) -> String:
	return str(TranslationServer.translate(NAMES[clampi(index_of(level), 0, NAMES.size() - 1)]))


## Journey label, e.g. "Chapter 1 of 10 · Morning Shore".
static func line(level: int, count: int) -> String:
	return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, chapter_count(count), name_of(level)]


## True for the last board of each chapter, and for the last board of the journey.
static func is_last_in_chapter(level: int, count: int) -> bool:
	return level >= 1 and level <= count and (level % SIZE == 0 or level == count)
