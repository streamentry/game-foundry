extends RefCounted
## Themed chapters of ten journey boards each (L9). The names read as a journey through
## one day and one season: dawn, morning, noon, dusk, night, then winter. Today's board
## is not in a chapter. Messages appear only when a journey board is solved.

const SIZE := 10
const NAMES := [
    "First Light", "Morning Shore", "Salt Wind", "Harbor Lights", "Long Noon",
    "Afternoon Dunes", "Golden Hour", "Evening Tide", "Lantern Row", "Blue Hour",
    "Winter Pier", "Last Snow",
]


## Chapter index (0-based) for a 1-based journey board number.
static func index_of(level: int) -> int:
    return maxi(level - 1, 0) / SIZE


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[mini(index_of(level), NAMES.size() - 1)]))


## Label for a journey board, e.g. "Chapter 2 of 12 · Morning Shore".
static func line(level: int, count: int) -> String:
    var total: int = (count + SIZE - 1) / SIZE
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for the tenth board of a chapter and for the final board of the journey.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level > 0 and (level % SIZE == 0 or level == count)


## Solve note for a journey board (1-based number): "" unless the board ends a chapter.
## The final board gets the whole-journey message instead.
static func completion_note(level: int, count: int) -> String:
    if level == count:
        return final_message(count)
    if not is_last_in_chapter(level, count):
        return ""
    return str(TranslationServer.translate("Chapter complete: %s. %s is open.")) % [
        name_of(level), name_of(level + 1)]


static func final_message(count: int) -> String:
    var total: int = (count + SIZE - 1) / SIZE
    return str(TranslationServer.translate("All %d chapters complete. Every board stays open to replay.")) % total
