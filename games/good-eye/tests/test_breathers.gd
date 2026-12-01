extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a level is its corner count
## plus 2 points for each point its target is tighter than 4.0, the same formula as
## tools/levelgen/good-eye.py `difficulty()`. Board 1 must be among the 3 easiest, and each
## window 8-10, 17-19, ..., 197-199 (one per breather at 9, 18, ..., 198) must hold a breather:
## a board scoring below the mean of the four boards before it and below the board after it.
const Factory = preload("res://scripts/shape_factory.gd")
const BREATHER_EVERY: int = 9

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Corners plus tightness, the same formula as the generator.
func _score(index: int) -> float:
    var corners: int = Factory.make_level(index).size()
    return float(corners) + 2.0 * (4.0 - Factory.level_target(index))


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(_score(index))
    return out


## A breather at 0-based index `b`: strictly below the mean of the four boards before it,
## and strictly below the board after. Compared as 4*s < sum, without division.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    var before: float = float(scores[b - 4]) + float(scores[b - 3]) + float(scores[b - 2]) + float(scores[b - 1])
    return 4.0 * float(scores[b]) < before and float(scores[b]) < float(scores[b + 1])


## Windows around each breather: [9k - 1, 9k + 1] for k = 1 .. boards / 9.
func _windows() -> Array:
    var out: Array = []
    for k in range(1, int(floor(Factory.COUNT / float(BREATHER_EVERY))) + 1):
        out.append([BREATHER_EVERY * k - 1, BREATHER_EVERY * k + 1])
    return out


func _initialize() -> void:
    var scores: Array = _scores()
    var parts: PackedStringArray = []
    for i in range(scores.size()):
        parts.append("%d: %.2f" % [i + 1, scores[i]])
    print("Good Eye difficulty scores (board: score): " + ", ".join(parts))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(float(scores[0]) <= float(ascending[2]),
        "board 1 is among the 3 easiest (score %.2f)" % float(scores[0]))

    var found: Array = []
    for window in _windows():
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("Good Eye breathers found at boards: %s" % str(found))

    print("Good Eye breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
