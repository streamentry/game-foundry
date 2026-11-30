extends RefCounted
## Ideas used by each journey board, read from the board data (pattern_factory.gd LEVELS).
## Mirrors tools/levelgen/odd-bloom.py tags_of(); tests/test_level_plan.gd checks the schedule.

const FIELDS: Array = ["petals", "rings", "leaves", "style", "mark"]
const DEFAULT_MOTIF: Dictionary = {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}
const IDEA_NAMES := {
    "odd:petals": "the odd flower differs in petal count",  # z4: not ui
    "odd:rings": "the odd flower differs in centre rings",  # z4: not ui
    "odd:leaves": "the odd flower differs in leaf count",  # z4: not ui
    "odd:style": "the odd flower differs in petal shape",  # z4: not ui
    "odd:mark": "the odd flower differs in centre mark",  # z4: not ui
    "near:petals": "the odd flower differs by one petal (subtle)",  # z4: not ui
    "near:leaves": "the odd flower differs by one leaf (subtle)",  # z4: not ui
    "surround:1": "the other flowers carry one feature away from the default",  # z4: not ui
    "surround:2": "the other flowers carry two features away from the default",  # z4: not ui
    "surround:3": "the other flowers carry three features away from the default",  # z4: not ui
    "surround:4": "the other flowers carry four features away from the default",  # z4: not ui
    "size:9": "a board of 9 flowers",  # z4: not ui
    "size:12": "a board of 12 flowers",  # z4: not ui
    "size:16": "a board of 16 flowers",  # z4: not ui
    "size:20": "a board of 20 flowers in five columns",  # z4: not ui
    "size:25": "a board of 25 flowers in five columns",  # z4: not ui
    "value:petals:3": "a flower with 3 petals appears",  # z4: not ui
    "value:petals:8": "a flower with 8 petals appears",  # z4: not ui
    "value:leaves:0": "a flower with no leaves appears",  # z4: not ui
    "value:leaves:3": "a flower with 3 leaves appears",  # z4: not ui
}


## Idea tags for one board. `level` is a LEVELS entry: count, field, usual, different, base.
static func ideas_in(level: Dictionary) -> Array:
    var field: String = str(level["field"])
    var usual: int = int(level["usual"])
    var different_value: int = int(level["different"])
    var typical: Dictionary = (level["base"] as Dictionary).duplicate(true)
    typical[field] = usual
    var different: Dictionary = typical.duplicate(true)
    different[field] = different_value

    var tags: Array = ["odd:" + field]
    var count: int = int(level["count"])
    if count != 6:
        tags.append("size:%d" % count)
    if (field == "petals" or field == "leaves") and absi(usual - different_value) == 1:
        tags.append("near:" + field)
    var surround: int = 0
    for name in FIELDS:
        if name != field and int(typical[name]) != int(DEFAULT_MOTIF[name]):
            surround += 1
    if surround > 0:
        tags.append("surround:%d" % surround)
    var petals: Array = [int(typical["petals"]), int(different["petals"])]
    var leaves: Array = [int(typical["leaves"]), int(different["leaves"])]
    if petals.has(3):
        tags.append("value:petals:3")
    if petals.has(8):
        tags.append("value:petals:8")
    if leaves.has(0):
        tags.append("value:leaves:0")
    if leaves.has(3):
        tags.append("value:leaves:3")
    return tags
