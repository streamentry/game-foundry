extends SceneTree
## No duplicate levels (QA checklist L3). Two levels are the same puzzle when one becomes the
## other under a rotation or reflection of the 4x4 board: the givens and dots move with their
## squares and keep their digits and their kind. Digits are NOT interchangeable here (a white
## dot means "differs by 1" and a black dot means "double"), so no digit relabelling is applied.
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var keys: Dictionary = {}
    for level_index in range(Factory.COUNT):
        var key: String = _canonical(Factory.make(level_index))
        if keys.has(key):
            expect(false, "level %d repeats level %d (same puzzle under rotation or reflection)" % [level_index + 1, int(keys[key]) + 1])
        else:
            keys[key] = level_index
    expect(keys.size() == Factory.COUNT, "all %d levels have distinct canonical keys (found %d)" % [Factory.COUNT, keys.size()])

    # The helper itself: every symmetry of a level gives the same key, and a planted copy is caught.
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        var key: String = _canonical(board)
        for k in range(8):
            expect(_canonical(_transform(board, k)) == key,
                "level %d keeps its key under symmetry %d" % [level_index + 1, k])
    var copy: Dictionary = _transform(Factory.make(0), 3)
    expect(_canonical(copy) == _canonical(Factory.make(0)), "a rotated copy of level 1 is recognised as the same puzzle")

    print("Level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)

## Square index for one of the 8 symmetries of a 4x4 board (0 = identity, 1-3 rotations, 4-7 reflections).
@warning_ignore("integer_division")
func _map(p: int, k: int) -> int:
    var r: int = p / 4
    var c: int = p % 4
    var moves: Array = [[r, c], [c, 3 - r], [3 - r, 3 - c], [3 - c, r],
        [r, 3 - c], [3 - r, c], [c, r], [3 - c, 3 - r]]
    return int(moves[k][0]) * 4 + int(moves[k][1])

func _transform(board: Dictionary, k: int) -> Dictionary:
    var givens: Array = []
    for pair in board["givens"]:
        givens.append([_map(int(pair[0]), k), int(pair[1])])
    var dots: Array = []
    for dot in board["dots"]:
        var a: int = _map(int(dot[0]), k)
        var b: int = _map(int(dot[1]), k)
        dots.append([mini(a, b), maxi(a, b), str(dot[2])])
    return {"name": board["name"], "size": board["size"], "givens": givens, "dots": dots}

## Smallest text over all 8 symmetries, so two boards match exactly when they are the same puzzle.
func _canonical(board: Dictionary) -> String:
    var best: String = ""
    for k in range(8):
        var moved: Dictionary = _transform(board, k)
        var given_text: Array = []
        for pair in moved["givens"]:
            given_text.append("%d:%d" % [int(pair[0]), int(pair[1])])
        given_text.sort()
        var dot_text: Array = []
        for dot in moved["dots"]:
            dot_text.append("%d-%d:%s" % [int(dot[0]), int(dot[1]), str(dot[2])])
        dot_text.sort()
        var text: String = ",".join(given_text) + "|" + ",".join(dot_text)
        if k == 0 or text < best:
            best = text
    return best
