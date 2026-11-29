extends SceneTree
## No duplicate levels (QA checklist L3). Two levels are the same puzzle when one becomes the
## other under a rotation or reflection of the 4x4 board (the givens and the dots move with
## their squares), or under the digit relabel k -> 5-k. That relabel is the only digit change
## that keeps the rule: "differs by exactly one" is preserved under k -> 5-k, and no other
## relabelling of 1-4 is. Digit identity matters otherwise, so no other relabel is applied.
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
    var plain_keys: Dictionary = {}
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        var key: String = _canonical(board, true)
        if keys.has(key):
            expect(false, "level %d repeats level %d (same puzzle under symmetry or digit relabel)" % [level_index + 1, int(keys[key]) + 1])
        else:
            keys[key] = level_index
        var plain: String = _canonical(board, false)
        if not plain_keys.has(plain):
            plain_keys[plain] = level_index
    expect(keys.size() == Factory.COUNT, "all %d levels have distinct canonical keys (found %d)" % [Factory.COUNT, keys.size()])

    # The helper itself: every symmetry and relabel of a level gives the same key.
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        var key: String = _canonical(board, true)
        for k in range(8):
            for relabel in [false, true]:
                expect(_canonical(_transform(board, k, relabel), true) == key,
                    "level %d keeps its key under symmetry %d (relabel %s)" % [level_index + 1, k, str(relabel)])
    var copy: Dictionary = _transform(Factory.make(0), 3, true)
    expect(_canonical(copy, true) == _canonical(Factory.make(0), true), "a rotated, relabelled copy of level 1 is recognised as the same puzzle")

    print("Level symmetry: %d checks, %d failures, %d distinct keys (%d without the digit relabel)" % [checks, failures, keys.size(), plain_keys.size()])
    quit(0 if failures == 0 else 1)

## Square index for one of the 8 symmetries of a 4x4 board (0 = identity, 1-3 rotations, 4-7 reflections).
@warning_ignore("integer_division")
func _map(p: int, k: int) -> int:
    var r: int = p / 4
    var c: int = p % 4
    var moves: Array = [[r, c], [c, 3 - r], [3 - r, 3 - c], [3 - c, r],
        [r, 3 - c], [3 - r, c], [c, r], [3 - c, 3 - r]]
    return int(moves[k][0]) * 4 + int(moves[k][1])

func _transform(board: Dictionary, k: int, relabel: bool) -> Dictionary:
    var givens: Array = []
    for pair in board["givens"]:
        var digit: int = int(pair[1])
        if relabel:
            digit = 5 - digit
        givens.append([_map(int(pair[0]), k), digit])
    var dots: Array = []
    for dot in board["dots"]:
        var a: int = _map(int(dot[0]), k)
        var b: int = _map(int(dot[1]), k)
        dots.append([mini(a, b), maxi(a, b)])
    return {"name": board["name"], "size": board["size"], "givens": givens, "dots": dots}

## Smallest text over the 8 symmetries (and the relabel when asked), so two boards match
## exactly when they are the same puzzle.
func _canonical(board: Dictionary, with_relabel: bool) -> String:
    var best: String = ""
    var relabels: Array = [false, true] if with_relabel else [false]
    for k in range(8):
        for relabel in relabels:
            var moved: Dictionary = _transform(board, k, relabel)
            var given_text: Array = []
            for pair in moved["givens"]:
                given_text.append("%d:%d" % [int(pair[0]), int(pair[1])])
            given_text.sort()
            var dot_text: Array = []
            for dot in moved["dots"]:
                dot_text.append("%d-%d" % [int(dot[0]), int(dot[1])])
            dot_text.sort()
            var text: String = ",".join(given_text) + "|" + ",".join(dot_text)
            if best == "" or text < best:
                best = text
    return best
