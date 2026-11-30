extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is its open
## squares: 25 minus the clues shown (givens), the same count as
## tools/levelgen/battleship-harbor.py `difficulty()`. Board 1 must be among the 3
## easiest, and each window around a breather position (9, 18, 27, ... up to the board
## count, +-1) must hold a breather: a board scoring below the mean of the four boards
## before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const STEP: int = 9
const SQUARES: int = 25

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Open squares of a board: every square that is not a given clue.
func _score(board: Dictionary) -> int:
    return SQUARES - (board["clues"] as Array).size()


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(_score(Factory.make(index)))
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
    print("battleship-harbor difficulty scores (board: open squares): " + ", ".join(
        PackedStringArray(range(scores.size()).map(func(i): return "%d: %d" % [i + 1, scores[i]]))))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var windows: Array = []
    var centre: int = STEP
    while centre <= scores.size():
        windows.append([centre - 1, mini(centre + 1, scores.size())])
        centre += STEP
    expect(windows.size() == scores.size() / STEP, "%d breather windows for %d boards" % [windows.size(), scores.size()])
    var found: Array = []
    for window in windows:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("battleship-harbor breathers found at boards: %s" % str(found))

    # Ramp (QA checklist L4): no board is a spike. Board i is a spike when its score is above
    # max(1.25 * next, next + 1), next = the hardest of the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for i in range(scores.size() - 5):
        var next: int = 0
        for k in range(1, 6):
            next = maxi(next, int(scores[i + k]))
        var score: int = int(scores[i])
        worst = maxf(worst, float(score) / float(maxi(next, 1)))
        if float(score) > maxf(1.25 * float(next), float(next + 1)):
            spikes += 1
            push_error("spike at board %d (score %d, next max %d)" % [i + 1, score, next])
    print("battleship-harbor ramp spikes=%d worst_ratio=%.3f" % [spikes, worst])
    expect(spikes == 0, "no ramp spike (%d found)" % spikes)

    print("battleship-harbor breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
