extends RefCounted
## Themed chapters of ten journey boards each (QA checklist L9). Boards are numbered from 1.
## The names follow one day at the shore into winter, so each chapter reads as a stage of a journey.

const SIZE := 10
const NAMES := [
    "Front Hall", "Morning Kitchen", "Sunroom", "Reading Nook", "Garden Room",
    "Long Gallery", "Music Room", "Lamplit Study", "Attic Window", "Quiet Bedroom",
]


## Zero-based chapter for a 1-based board number.
static func index_of(level: int) -> int:
    return clampi(floori(float(level - 1) / SIZE), 0, NAMES.size() - 1)


static func name_of(level: int) -> String:
    return str(TranslationServer.translate(NAMES[index_of(level)]))


## "Chapter 1 of 10 · Morning Shore" for a board in a game of `count` boards.
static func line(level: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    return str(TranslationServer.translate("Chapter %d of %d · %s")) % [index_of(level) + 1, total, name_of(level)]


## True for the last board of each chapter (10, 20, ...) and for the final board of the game.
static func is_last_in_chapter(level: int, count: int) -> bool:
    return level == count or (level % SIZE == 0 and level < count)


## "House plan: 1 of 10 rooms finished. Morning Kitchen: 3 of 10 boards." for `solved` boards
## finished out of `count`. Whole chapters count as finished rooms.
static func house_line(solved: int, count: int) -> String:
    var total: int = ceili(float(count) / SIZE)
    var done: int = clampi(solved, 0, count)
    if done >= count:
        return str(TranslationServer.translate("Every room is finished."))
    var finished: int = clampi(done / SIZE, 0, total)
    var current: int = index_of(done + 1)
    var done_in_room: int = done - current * SIZE
    return str(TranslationServer.translate("House plan: %d of %d rooms finished. %s: %d of %d boards.")) % [
        finished, total, name_of(done + 1), done_in_room, SIZE]
