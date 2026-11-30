extends RefCounted
## Ideas a board uses, computed from the board data (DESIGN.md § Level plan).
## tools/levelgen/skyline-steps.py mirrors these rules in tags_of(); keep them in step.
## Clue values 1 and 3 are core (every full-clue board without givens needs both), so they
## are not ideas. A clue of 4 and the 1-4 opposite pair are one idea.

const IDEA_NAMES := {
    "clue4": "a clue of 4: every building in that line shows, with a 1 on the far end",  # z4: not ui
    "given": "a given height on the board",  # z4: not ui
    "clue2_next": "a clue of 2 with a given height in its first two squares",  # z4: not ui
    "sparse": "some edge clues left blank",  # z4: not ui
    "given_mid": "a given height in the centre",  # z4: not ui
    "givens2": "two or more given heights",  # z4: not ui
    "given_corner": "a given height in a corner square",  # z4: not ui
    "givens3": "three or more given heights",  # z4: not ui
    "empty_side": "one whole edge with no clues",  # z4: not ui
}

const CENTRE := [5, 6, 9, 10]
const CORNERS := [0, 3, 12, 15]


## Sorted idea tags used by one board. Each tag is a key of IDEA_NAMES.
static func ideas_in(level: Dictionary) -> Array:
    var tags: Dictionary = {}
    var side: Array = level["side"]
    var givens: Dictionary = {}
    for pair in level["givens"]:
        givens[int(pair[0])] = int(pair[1])
    for e in range(4):
        var edge: Array = side[e]
        var empty := true
        for i in range(4):
            var v: int = int(edge[i])
            if v == 4:
                tags["clue4"] = true
            if v == 0:
                tags["sparse"] = true
            else:
                empty = false
        if empty:
            tags["empty_side"] = true
    if not givens.is_empty():
        tags["given"] = true
    if givens.size() >= 2:
        tags["givens2"] = true
    if givens.size() >= 3:
        tags["givens3"] = true
    for cell in givens:
        if CENTRE.has(cell):
            tags["given_mid"] = true
        if CORNERS.has(cell):
            tags["given_corner"] = true
    for entry in _near_lines(side):
        if int(entry[0]) != 2:
            continue
        for cell in entry[1]:
            if givens.has(cell):
                tags["clue2_next"] = true
    var out: Array = tags.keys()
    out.sort()
    return out


## Each sight line as [clue, first two cells from the viewer], for all 16 lines.
static func _near_lines(side: Array) -> Array:
    var out: Array = []
    for c in range(4):
        out.append([int(side[0][c]), [c, c + 4]])
        out.append([int(side[1][c]), [12 + c, 8 + c]])
    for r in range(4):
        out.append([int(side[2][r]), [4 * r, 4 * r + 1]])
        out.append([int(side[3][r]), [4 * r + 3, 4 * r + 2]])
    return out
