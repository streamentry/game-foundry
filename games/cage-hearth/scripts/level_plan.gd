extends RefCounted
## Idea tags for Cage Hearth boards (QA checklist L5, G6). ideas_in() reads a board's
## cages and returns the idea tags it uses, so the schedule is checked against the data
## and not against a table by board number. The rules mirror cage_ideas() and
## board_ideas() in tools/levelgen/cage-hearth.py. Pure data, no UI.

const IDEA_NAMES := {
    "add": "a two-square + cage (sum)",  # z4: not ui
    "eq": "a single square with a fixed digit (=)",  # z4: not ui
    "mul": "a two-square × cage (product)",  # z4: not ui
    "sub": "a two-square − cage (difference)",  # z4: not ui
    "div": "a two-square ÷ cage (exact quotient)",  # z4: not ui
    "tri_add": "a three-square + cage",  # z4: not ui
    "tri_mul": "a three-square × cage",  # z4: not ui
    "bigprod": "a large product clue (× 12 or more)",  # z4: not ui
    "big_diff": "a large difference clue (− 2 or more)",  # z4: not ui
    "bigquot": "a large quotient clue (÷ 3 or more)",  # z4: not ui
    "sparse": "a sparse board of six or fewer cages with bigger groups",  # z4: not ui
    "crowded": "a crowded board of eleven or more cages",  # z4: not ui
}
const SPARSE_MAX: int = 6
const CROWDED_MIN: int = 11
const BIG_PRODUCT: int = 12
const BIG_DIFF: int = 2
const BIG_QUOT: int = 3


## Sorted idea tags used by a board (level dictionary with a "cages" array).
static func ideas_in(level: Dictionary) -> Array:
    var tags: Dictionary = {}
    var cages: Array = level.get("cages", [])
    for cage in cages:
        for tag in _cage_ideas(cage):
            tags[tag] = true
    if cages.size() <= SPARSE_MAX:
        tags["sparse"] = true
    if cages.size() >= CROWDED_MIN:
        tags["crowded"] = true
    var out: Array = tags.keys()
    out.sort()
    return out


static func _cage_ideas(cage: Dictionary) -> Array:
    var size: int = cage["cells"].size()
    var op: String = str(cage["op"])
    var target: int = int(cage["target"])
    var tags: Array = []
    if size == 1:
        tags.append("eq")
    elif size == 2:
        match op:
            "+":
                tags.append("add")
            "×":
                tags.append("mul")
            "−":
                tags.append("sub")
            "÷":
                tags.append("div")
    elif size == 3:
        match op:
            "+":
                tags.append("tri_add")
            "×":
                tags.append("tri_mul")
    if op == "×" and target >= BIG_PRODUCT:
        tags.append("bigprod")
    if op == "−" and target >= BIG_DIFF:
        tags.append("big_diff")
    if op == "÷" and target >= BIG_QUOT:
        tags.append("bigquot")
    return tags
