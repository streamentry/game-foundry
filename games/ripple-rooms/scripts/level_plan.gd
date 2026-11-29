extends RefCounted
## Ideas a board uses, computed from the board data (DESIGN.md § Level plan).
## tools/levelgen/ripple-rooms.py mirrors these rules in tags_of(); keep them in step.
## The core rule (rooms 1..size plus the ripple distance) is not an idea: every board uses it.

const IDEA_NAMES := {
    "room4": "a room of four squares",  # z4: not ui
    "sparse": "five or fewer given digits",  # z4: not ui
    "clue4": "a given digit 4",  # z4: not ui
    "double4": "two or more rooms of four squares",  # z4: not ui
    "very_sparse": "three or fewer given digits",  # z4: not ui
    "few_rooms": "five or fewer rooms",  # z4: not ui
    "no_givens": "no given digits: the board starts empty",  # z4: not ui
    "corner": "a given digit in a corner square",  # z4: not ui
    "triple4": "three or more rooms of four squares",  # z4: not ui
}

const CORNERS := [0, 3, 12, 15]


## Sorted idea tags used by one board. Each tag is a key of IDEA_NAMES.
static func ideas_in(level: Dictionary) -> Array:
    var tags: Dictionary = {}
    var rooms: Array = level["rooms"]
    var givens: Array = level["givens"]
    var fours: int = 0
    for room in rooms:
        if room.size() == 4:
            tags["room4"] = true
            fours += 1
    if fours >= 2:
        tags["double4"] = true
    if rooms.size() <= 5:
        tags["few_rooms"] = true
    if fours >= 3:
        tags["triple4"] = true
    if givens.is_empty():
        tags["no_givens"] = true
    if givens.size() <= 5:
        tags["sparse"] = true
    if givens.size() <= 3:
        tags["very_sparse"] = true
    for pair in givens:
        var cell: int = int(pair[0])
        var digit: int = int(pair[1])
        if digit == 4:
            tags["clue4"] = true
        if CORNERS.has(cell):
            tags["corner"] = true
    var out: Array = tags.keys()
    out.sort()
    return out

