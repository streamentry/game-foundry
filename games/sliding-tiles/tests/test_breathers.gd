extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is its stored
## shortest solution depth (`minimum`), which test_hints.gd checks against the solver.
## Board 1 must be among the 3 easiest, and each window must hold a breather: a board
## scoring below the mean of the four boards before it and below the board after.
## Breathers sit at boards 9, 18, ..., 171 and 179 of the 180-board round (the last
## window runs to the final board). Order is set by build() in
## tools/levelgen/sliding-tiles.py.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [
    [8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73],
    [80, 82], [89, 91], [98, 100], [107, 109], [116, 118], [125, 127], [134, 136],
    [143, 145], [152, 154], [161, 163], [170, 172], [178, 180],
]

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(int(Factory.make(index)["minimum"]))
    return out


## A breather at 1-based board `number` (0-based index `b`): strictly below the mean of
## the four boards before it, and strictly below the board after. Compared as 4*s < sum.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = _scores()
    print("sliding-tiles depth scores (board: moves): " + ", ".join(
        PackedStringArray(range(scores.size()).map(func(i): return "%d: %d" % [i + 1, scores[i]]))))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("sliding-tiles breathers found at boards: %s" % str(found))

    print("sliding-tiles breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
