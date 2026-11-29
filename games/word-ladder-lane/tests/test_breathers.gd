extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is
## moves * 10 + shown cards + dead-end cards, where a dead-end card is a shown card that
## is not on the reference (shortest) route. The same formula is `score()` in
## tools/levelgen/word-ladder-lane.py. Board 1 must be among the 3 easiest, and each
## window 9k-1 .. 9k+1 (k = 1..22, so 8-10 up to 197-199) must hold a breather: a board
## with the same move count that scores below the mean of the four boards before it and
## below the board after.
const Factory = preload("res://scripts/level_factory.gd")


## One window per breather board 9, 18, ..., 198.
func _windows() -> Array:
    var out: Array = []
    for k in range(1, 23):
        out.append([9 * k - 1, 9 * k + 1])
    return out

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _score(index: int) -> int:
    var board: Dictionary = Factory.make(index)
    var words: Array = board["words"]
    var on_route: Dictionary = {}
    for step in Factory.reference_solution(index):
        on_route[words[int(step) - 1]] = true
    var dead: int = 0
    for word in words:
        if not on_route.has(word):
            dead += 1
    return int(board["moves"]) * 10 + words.size() + dead


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(_score(index))
    return out


func _moves(index: int) -> int:
    return int(Factory.make(index)["moves"])


## A breather at 0-based index `b`: same move count as the four boards before it, its
## score strictly below their mean (4 * s < sum) and strictly below the board after.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    if _moves(b) != _moves(b - 4) or _moves(b) != _moves(b + 1):
        return false
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = _scores()
    print("word-ladder-lane difficulty scores (board: score): " + ", ".join(
        PackedStringArray(range(scores.size()).map(func(i): return "%d: %d" % [i + 1, scores[i]]))))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found: Array = []
    for window in _windows():
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("word-ladder-lane breathers found at boards: %s" % str(found))

    print("word-ladder-lane breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
