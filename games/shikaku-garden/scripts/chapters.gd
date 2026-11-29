extends RefCounted
## Themed chapters of ten journey gardens each (QA checklist L9). Gardens are numbered from 1.
## The names follow a garden through the seasons, so each chapter reads as a stage of a year.

const SIZE := 10
const NAMES := [
    "Spring Border", "Blossom Walk", "Rose Terrace", "Summer Lawn", "Orchard Path",
    "Harvest Gate", "Autumn Hedge", "Lantern Garden", "Frost Garden", "Winter Hearth",
]


## Zero-based chapter for a 1-based garden number.
static func index_of(level: int) -> int:
    return clampi(floori(float(level - 1) / SIZE), 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(level)]))


## "Chapter 1 of 10 · Spring Border" for a garden in a game of `count` gardens.
static func line(level: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for the last garden of each chapter (10, 20, ...) and for the final garden of the game.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level % SIZE == 0 and level < count)
