extends RefCounted
## Themed chapters of ten journey puzzles (QA checklist L9). A journey reads as a walk
## from a first crossing to the homeward road. Levels are 1-based puzzle numbers.

const SIZE := 10
const NAMES := [
    "Dawn Causeway", "Harbor Steps", "Winter Crossing", "Spring Lanes", "Summer Quay",
    "Autumn Path", "Hillside Trail", "Ferry Landing", "Lantern Road", "Fern Gate",
    "Dune Crossing", "Cedar Lanes", "Willow Ford", "Copper Ridge", "Evening Quay",
    "Stone Causeway", "Silver Trail", "Starlit Landing", "Homeward Road",
]


## Zero-based chapter for a puzzle number.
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
