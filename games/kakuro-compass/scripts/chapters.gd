extends RefCounted
## Pure chapter grouping and milestone wording. Six chapters of ten boards each.
## No nodes, no timers: messages appear only when a board is solved.

const Factory = preload("res://scripts/level_factory.gd")

const SIZE: int = 10
const NAMES: Array = ["Harbor Mornings", "Lantern Streets", "Orchard Rows", "Mill and Market", "Ridge and Ferry", "Lighthouse Evenings"]


static func chapter_of(level_index: int) -> int:
    return clampi(int(level_index / SIZE), 0, NAMES.size() - 1)


static func position_in_chapter(level_index: int) -> int:
    return clampi(level_index, 0, Factory.COUNT - 1) % SIZE + 1


static func heading(level_index: int) -> String:
    var chapter: int = chapter_of(level_index)
    return "Chapter %d · %s  •  board %d of %d" % [
        chapter + 1, NAMES[chapter], position_in_chapter(level_index), SIZE]


## Returns a message only when the count of solved boards crosses a multiple of 10.
static func milestone(unlocked_before: int, unlocked_after: int) -> String:
    var before: int = unlocked_before - 1
    var after: int = unlocked_after - 1
    if after <= before or after % SIZE != 0 or after < SIZE or after > (NAMES.size() - 1) * SIZE:
        return ""
    var finished: int = after / SIZE - 1
    return "✓ Chapter complete: %s. %d crossings solved; %s is open." % [
        NAMES[finished], after, NAMES[finished + 1]]


static func final_message() -> String:
    return "✓ All six chapters complete. Sixty crossings solved. Every board stays open to replay."
