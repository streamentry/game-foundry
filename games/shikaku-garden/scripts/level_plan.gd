extends RefCounted
## Idea tags for Shikaku Garden boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a property of a board that the player meets: a clue of a given size, a clue's
## place, a clue with one rectangle it can take, a rectangle forced once its neighbours are
## ruled out, a dense set of clues, or the size of the garden. Mirrors tags_of() in
## tools/levelgen/shikaku-garden.py: keep the two in step.

const IDEA_NAMES := {
    "strip": "a clue of 3, 5 or 7 squares, which only a straight strip can cover",  # z4: not ui
    "square": "a square clue of 4, 9, 16, 25, 36 or 49 squares",  # z4: not ui
    "large": "a clue of 8 or more squares",  # z4: not ui
    "corner": "a clue on a corner square of the garden",  # z4: not ui
    "only_one": "a clue with exactly one rectangle it can take",  # z4: not ui
    "elimination": "a clue whose rectangle is forced once the rectangles of other clues are ruled out",  # z4: not ui
    "many": "ten or more numbers on one garden",  # z4: not ui
    "size5": "a 5 by 5 garden",  # z4: not ui
    "size6": "a 6 by 6 garden",  # z4: not ui
    "size7": "a 7 by 7 garden",  # z4: not ui
}

const STRIP_AREAS := [3, 5, 7]
const SQUARE_AREAS := [4, 9, 16, 25, 36, 49]


## Idea tags a board uses, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level.get("size", 0))
    var clues: Array = level.get("clues", [])
    if n < 4 or n > 7 or clues.is_empty():
        return []
    var options: Array = _options(n, clues)
    for rects in options:
        if rects.is_empty():
            return []
    var out: Dictionary = {}
    for clue in clues:
        var area: int = int(clue[2])
        var row: int = int(clue[0])
        var col: int = int(clue[1])
        if STRIP_AREAS.has(area):
            out["strip"] = true
        if SQUARE_AREAS.has(area):
            out["square"] = true
        if area >= 8:
            out["large"] = true
        if (row == 0 or row == n - 1) and (col == 0 or col == n - 1):
            out["corner"] = true
    for rects in options:
        if rects.size() == 1:
            out["only_one"] = true
    if _eliminates(n, options):
        out["elimination"] = true
    if clues.size() >= 10:
        out["many"] = true
    if n >= 5:
        out["size%d" % n] = true
    return out.keys()


## For each clue, every rectangle of the right area that holds only that clue.
static func _options(n: int, clues: Array) -> Array:
    var out: Array = []
    for clue in clues:
        var row: int = int(clue[0])
        var col: int = int(clue[1])
        var area: int = int(clue[2])
        var rects: Array = []
        for height in range(1, n + 1):
            if area % height != 0:
                continue
            var width: int = area / height
            if width > n:
                continue
            for top in range(maxi(0, row - height + 1), mini(row, n - height) + 1):
                for left in range(maxi(0, col - width + 1), mini(col, n - width) + 1):
                    var rect: Array = [top, left, height, width]
                    if _holding(clues, rect) == 1:
                        rects.append(rect)
        out.append(rects)
    return out


## Number of clues whose square lies inside rect.
static func _holding(clues: Array, rect: Array) -> int:
    var found: int = 0
    for clue in clues:
        var row: int = int(clue[0])
        var col: int = int(clue[1])
        if row >= rect[0] and row < rect[0] + rect[2] and col >= rect[1] and col < rect[1] + rect[3]:
            found += 1
    return found


static func _mask(n: int, rect: Array) -> int:
    var mask: int = 0
    for row in range(int(rect[0]), int(rect[0]) + int(rect[2])):
        for col in range(int(rect[1]), int(rect[1]) + int(rect[3])):
            mask |= 1 << (row * n + col)
    return mask


## Naked-single propagation: a clue with one rectangle left once the decided rectangles are
## ruled out is decided. True when a clue that had several rectangles is decided this way.
static func _eliminates(n: int, options: Array) -> bool:
    var placed: int = 0
    var decided: Array = []
    for i in range(options.size()):
        decided.append(false)
    var found: bool = false
    var changed: bool = true
    while changed:
        changed = false
        for i in range(options.size()):
            if decided[i]:
                continue
            var legal: Array = []
            for rect in options[i]:
                if (_mask(n, rect) & placed) == 0:
                    legal.append(rect)
            if legal.size() == 1:
                if options[i].size() > 1:
                    found = true
                placed |= _mask(n, legal[0])
                decided[i] = true
                changed = true
    return found
