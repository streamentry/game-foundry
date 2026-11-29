extends RefCounted
## Ideas a board uses, computed from the board data (DESIGN.md § Level plan).
## tools/levelgen/kropki-pairs.py mirrors these rules in tags_of(); keep them in step.

const IDEA_NAMES := {
    "white": "white dots: neighbouring digits differ by one",  # z4: not ui
    "black": "black dots: one digit is double the other",  # z4: not ui
    "bare": "no givens: the board starts from dots alone",  # z4: not ui
    "center": "a dot joining two central squares",  # z4: not ui
    "border": "a dot running along the outer edge",  # z4: not ui
    "junction": "a square touched by three dots",  # z4: not ui
    "meet": "a square where a white and a black dot meet",  # z4: not ui
    "dense": "ten or more dots",  # z4: not ui
    "corner": "a given digit in a corner square",  # z4: not ui
    "three_givens": "three or more given digits",  # z4: not ui
    "sparse": "five or fewer dots",  # z4: not ui
    "very_dense": "thirteen or more dots",  # z4: not ui
}

const CORNERS := [0, 3, 12, 15]
const CENTRE := [5, 6, 9, 10]


## Sorted idea tags used by one board. Each tag is a key of IDEA_NAMES.
static func ideas_in(level: Dictionary) -> Array:
    var tags: Dictionary = {}
    var dots: Array = level["dots"]
    var givens: Array = level["givens"]
    var degree: Dictionary = {}
    var kinds_at: Dictionary = {}
    for dot in dots:
        var a: int = int(dot[0])
        var b: int = int(dot[1])
        var kind: String = str(dot[2])
        tags["white" if kind == "W" else "black"] = true
        if CENTRE.has(a) and CENTRE.has(b):
            tags["center"] = true
        if _is_border(a, b):
            tags["border"] = true
        for cell in [a, b]:
            degree[cell] = int(degree.get(cell, 0)) + 1
            if not kinds_at.has(cell):
                kinds_at[cell] = {}
            kinds_at[cell][kind] = true
    for cell in degree:
        if int(degree[cell]) >= 3:
            tags["junction"] = true
        if kinds_at[cell].size() == 2:
            tags["meet"] = true
    if givens.is_empty():
        tags["bare"] = true
    for pair in givens:
        if CORNERS.has(int(pair[0])):
            tags["corner"] = true
    if givens.size() >= 3:
        tags["three_givens"] = true
    if dots.size() >= 10:
        tags["dense"] = true
    if dots.size() >= 13:
        tags["very_dense"] = true
    if dots.size() <= 5:
        tags["sparse"] = true
    var out: Array = tags.keys()
    out.sort()
    return out


## True when both squares of a dot lie on the same outer edge of the 4x4 board.
@warning_ignore("integer_division")
static func _is_border(a: int, b: int) -> bool:
    var ra: int = a / 4
    var ca: int = a % 4
    var rb: int = b / 4
    var cb: int = b % 4
    return (ra == rb and (ra == 0 or ra == 3)) or (ca == cb and (ca == 0 or ca == 3))
