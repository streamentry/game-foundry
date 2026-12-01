extends RefCounted
## Idea tags a board uses, computed from its data: size, givens (clue number -> cell) and the
## reference path ("solution": path[k] is the cell of number k + 1). Pure; mirrors
## tools/levelgen/hidato-walk.py ideas_of(). The schedule itself is checked in tests/test_level_plan.gd.

const IDEA_NAMES := {
    "diag": "The path needs a diagonal step.", # z4: not ui
    "gap2": "Two missing numbers in a row between clues.", # z4: not ui
    "turnback": "The path folds back along one axis.", # z4: not ui
    "size5": "A 5 by 5 board.", # z4: not ui
    "corner": "Number 1 sits in a corner square.", # z4: not ui
    "clue_2": "Number 2 is shown as a clue.", # z4: not ui
    "size6": "A 6 by 6 board.", # z4: not ui
    "sparse": "A third or fewer of the squares are clues.", # z4: not ui
    "gap4": "Four missing numbers in a row between clues.", # z4: not ui
    "gap6": "Six missing numbers in a row between clues.", # z4: not ui
    "zigzag": "Two diagonal steps in a row.", # z4: not ui
    "clue_4": "Number 4 is shown as a clue.", # z4: not ui
    "corner_both": "Number 1 and the last number both sit in corners.", # z4: not ui
    "clue_nm1": "The number before the last is shown as a clue.", # z4: not ui
}


static func ideas_in(level: Dictionary) -> Array:
    var size: int = int(level.get("size", 4))
    var total: int = size * size
    var clues: Dictionary = {}
    for clue in level["givens"]:
        clues[int(clue[0])] = int(clue[1])
    var tags: Array = []
    if size == 5:
        tags.append("size5")
    if size == 6:
        tags.append("size6")
    var nums: Array = clues.keys()
    nums.sort()
    var longest := 0
    for i in range(nums.size() - 1):
        longest = maxi(longest, int(nums[i + 1]) - int(nums[i]) - 1)
    if longest >= 2:
        tags.append("gap2")
    if longest >= 4:
        tags.append("gap4")
    if longest >= 6:
        tags.append("gap6")
    if 3 * clues.size() <= total:
        tags.append("sparse")
    if clues.has(2):
        tags.append("clue_2")
    if clues.has(4):
        tags.append("clue_4")
    if clues.has(total - 1):
        tags.append("clue_nm1")
    if _is_corner(int(clues[1]), size):
        tags.append("corner")
        if _is_corner(int(clues[total]), size):
            tags.append("corner_both")
    var path: Array = level.get("solution", [])
    if path.size() == total:
        var steps: Array = []
        for k in range(total - 1):
            steps.append(_step(int(path[k]), int(path[k + 1]), size))
        var any_diag := false
        var zigzag := false
        var turnback := false
        for k in range(steps.size()):
            if _is_diag(steps[k]):
                any_diag = true
            if k + 1 < steps.size():
                if _is_diag(steps[k]) and _is_diag(steps[k + 1]):
                    zigzag = true
                if _flips(steps[k], steps[k + 1]):
                    turnback = true
        if any_diag:
            tags.append("diag")
        if zigzag:
            tags.append("zigzag")
        if turnback:
            tags.append("turnback")
    return tags


static func _step(a: int, b: int, size: int) -> Vector2i:
    return Vector2i(int(b / size) - int(a / size), b % size - a % size)


static func _is_diag(step: Vector2i) -> bool:
    return absi(step.x) == 1 and absi(step.y) == 1


static func _flips(s1: Vector2i, s2: Vector2i) -> bool:
    return s1.x * s2.x < 0 or s1.y * s2.y < 0


static func _is_corner(cell: int, size: int) -> bool:
    var r: int = int(cell / size)
    var c: int = cell % size
    return (r == 0 or r == size - 1) and (c == 0 or c == size - 1)
