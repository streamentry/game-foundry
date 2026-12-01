extends SceneTree
## No duplicate boards (QA checklist L3). A pyramid has one symmetry that keeps its
## rules: the left-right mirror (bottom stones 1-4 swap ends; the apex and the
## middle stone stay put). Digits are not interchangeable, because the sums depend
## on their values, so no relabelling is applied. Each board gets a canonical key:
## the smaller of its clue set and its mirrored clue set. All 200 keys must be distinct.
## The mirror is also checked as a true symmetry: the mirrored reference answer must
## solve the mirrored board.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
## Where each stone goes under a left-right mirror (see Rules.values for the layout).
const MIRROR: Array = [3, 2, 1, 0, 6, 5, 4, 8, 7, 9]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Clue set as a sorted "position:value" list, optionally mirrored.
func _clue_key(clues: Array, mirror: bool) -> String:
    var parts: PackedStringArray = []
    for pair in clues:
        var position: int = int(pair[0])
        if mirror:
            position = int(MIRROR[position])
        parts.append("%d:%d" % [position, int(pair[1])])
    parts.sort()
    return ",".join(parts)


func _canonical(clues: Array) -> String:
    var plain: String = _clue_key(clues, false)
    var mirrored: String = _clue_key(clues, true)
    return plain if plain < mirrored else mirrored


func _initialize() -> void:
    var keys: Dictionary = {}
    var same_answer: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board["clues"])
        expect(not keys.has(key), "level %d duplicates level %d under mirror" % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index

        # The mirror is a real symmetry: the mirrored answer solves the mirrored board.
        var mirrored_clues: Array = []
        for pair in board["clues"]:
            mirrored_clues.append([MIRROR[int(pair[0])], int(pair[1])])
        var answer: Array = Factory.reference_solution(index)
        var mirrored_answer: Array = [int(answer[3]), int(answer[2]), int(answer[1]), int(answer[0])]
        var mirrored_board: Dictionary = {"name": "mirror", "size": 4, "clues": mirrored_clues}
        expect(Rules.complete(mirrored_board, mirrored_answer),
            "level %d mirrored answer solves the mirrored board" % (index + 1))

        var answer_key: String = "%d%d%d%d" % [answer[0], answer[1], answer[2], answer[3]]
        if not same_answer.has(answer_key):
            same_answer[answer_key] = []
        same_answer[answer_key].append(index + 1)

    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Information only: two boards may share a base answer while their clues differ.
    # That is not a duplicate board, so it does not fail the check.
    for answer_key in same_answer:
        var levels: Array = same_answer[answer_key]
        if levels.size() > 1:
            var names: PackedStringArray = []
            for n in levels:
                names.append(str(n))
            print("note: levels %s share the base answer %s with different clues" % [",".join(names), answer_key])
    print("number pyramid level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
