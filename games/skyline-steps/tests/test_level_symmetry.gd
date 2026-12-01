extends SceneTree
## No duplicate levels (QA checklist L3). Two levels are the same puzzle when one becomes the
## other under a rotation or reflection of the 4x4 board. Each edge clue is a sight line that
## starts at an edge square and runs inward, so under a symmetry the clue moves to the side its
## line now starts from (a top clue can become a left clue). Givens move with their squares and
## keep their heights. Heights are NOT interchangeable (1 is short and 4 is tall), so no
## relabelling is applied.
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

    # Every symmetry of a level has the same key, and a rotated copy is recognised as the same puzzle.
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

## The sight line behind each of the 16 clues, in side order (top, bottom, left, right):
## [first square seen, next square inward].
func _lines() -> Array:
    var out: Array = []
    for c in range(4):
        out.append([c, 4 + c])
    for c in range(4):
        out.append([12 + c, 8 + c])
    for r in range(4):
        out.append([r * 4, r * 4 + 1])
    for r in range(4):
        out.append([r * 4 + 3, r * 4 + 2])
    return out

## The same level after symmetry k, with its clues moved to the side their sight line now starts from.
@warning_ignore("integer_division")
func _transform(board: Dictionary, k: int) -> Dictionary:
    var side: Array = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
    var lines: Array = _lines()
    for i in range(16):
        var clue: int = int(board["side"][i / 4][i % 4])
        if clue == 0:
            continue
        var start: int = _map(int(lines[i][0]), k)
        var step: int = _map(int(lines[i][1]), k) - start
        var edge: int = 0
        var index: int = 0
        if step == 4:
            edge = 0
            index = start % 4
        elif step == -4:
            edge = 1
            index = start % 4
        elif step == 1:
            edge = 2
            index = start / 4
        else:
            edge = 3
            index = start / 4
        side[edge][index] = clue
    var givens: Array = []
    for pair in board["givens"]:
        givens.append([_map(int(pair[0]), k), int(pair[1])])
    return {"name": board["name"], "size": board["size"], "side": side, "givens": givens}

## Text for one level in its own orientation: every sight line with its clue, and every given.
func _key(board: Dictionary) -> String:
    var clue_text: Array = []
    var lines: Array = _lines()
    for i in range(16):
        var clue: int = int(board["side"][i / 4][i % 4])
        if clue > 0:
            clue_text.append("%d>%d:%d" % [int(lines[i][0]), int(lines[i][1]), clue])
    clue_text.sort()
    var given_text: Array = []
    for pair in board["givens"]:
        given_text.append("%d:%d" % [int(pair[0]), int(pair[1])])
    given_text.sort()
    return ",".join(clue_text) + "|" + ",".join(given_text)

## Smallest key over all 8 symmetries, so two levels match exactly when they are the same puzzle.
func _canonical(board: Dictionary) -> String:
    var best: String = ""
    for k in range(8):
        var text: String = _key(_transform(board, k))
        if k == 0 or text < best:
            best = text
    return best
