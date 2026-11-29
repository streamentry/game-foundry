extends RefCounted
## Themed chapters of ten journey boards (QA checklist L9). A journey reads as a day
## from morning shore to homeward tide. Levels are 1-based board numbers.

const SIZE := 10
const NAMES := [
    "Seed Packets", "First Shoots", "Crocus Bed", "Tulip Rows", "Bluebell Wood",
    "Lilac Hedge", "Peony Border", "Rose Arch", "Lavender Path", "Sweet Pea Fence",
    "Poppy Field", "Sunflower Patch", "Dahlia Bed", "Aster Corner", "Chrysanthemums",
    "Late Roses", "Seed Heads", "Frost Garden", "Winter Hellebore", "Snowdrop Morning",
]


## Zero-based chapter for a board number.
static func index_of(level: int) -> int:
    return maxi(0, (level - 1) / SIZE)


static func name_of(level: int) -> String:
    return _t(NAMES[index_of(level)])


static func line(level: int, count: int) -> String:
    return _t("Chapter %d of %d · %s") % [index_of(level) + 1, ceili(float(count) / SIZE), name_of(level)]


static func is_last_in_chapter(level: int, count: int) -> bool:
    return level % SIZE == 0 or level == count


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
