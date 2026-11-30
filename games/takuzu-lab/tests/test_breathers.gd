extends SceneTree
## Breather boards (QA checklist L6). Effort per board is the solver's row placements for a
## full search (LevelPlan.effort, the same search as tools/levelgen/takuzu-lab.py solve()).
## Checks: board 1 is among the 3 easiest boards; each breather at 9, 18, ..., up to COUNT
## (117) is below the mean of the 4 boards before it and below the board after it; and every
## window (p-1 .. p+1) holds a breather.

const Factory = preload("res://scripts/puzzle_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const STEP := 9

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


## Breather at 1-based position p: below the mean of the 4 boards before it and below the next.
func _is_breather(scores: Array, p: int) -> bool:
    if p < 5 or p >= scores.size():
        return false
    var before_mean: float = 0.0
    for k in range(p - 4, p):
        before_mean += scores[k - 1]
    before_mean /= 4.0
    var value: int = scores[p - 1]
    return value < before_mean and value < scores[p]


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("breather watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var count: int = Factory.COUNT
    _expect(count == 120, "120 boards (got %d)" % count)

    var scores: Array = []
    for i in range(count):
        var level: Dictionary = Factory.make_level(i)
        _expect(not level.is_empty(), "board %d loads" % (i + 1))
        scores.append(LevelPlan.effort(level["givens"]) if not level.is_empty() else -1)
    print("effort per board: " + str(scores))

    # Board 1 is among the 3 easiest boards.
    var ranked: Array = []
    for i in range(count):
        ranked.append([scores[i], i + 1])
    ranked.sort()
    var board_one_rank: int = -1
    for rank in range(ranked.size()):
        if ranked[rank][1] == 1:
            board_one_rank = rank
    _expect(board_one_rank >= 0 and board_one_rank < 3, "board 1 is among the 3 easiest (rank %d)" % (board_one_rank + 1))

    # Breather positions: 9, 18, ..., 117 (117 is the last one with a board after it).
    var positions: Array = []
    var p: int = STEP
    while p <= count:
        positions.append(p)
        p += STEP
    _expect(positions.back() >= count - 3, "breathers run to the end (last %d)" % positions.back())
    for position in positions:
        var is_breather: bool = _is_breather(scores, position)
        _expect(is_breather, "position %d is a breather (score %d)" % [position, scores[position - 1]])
        if position > 4 and position < count:
            var before: float = (scores[position - 5] + scores[position - 4] + scores[position - 3] + scores[position - 2]) / 4.0
            print("breather at %d: score %d, mean of 4 before %.2f, next %d" % [
                position, scores[position - 1], before, scores[position],
            ])

    # Every window p-1..p+1 holds a breather.
    for position in positions:
        var found: bool = false
        for q in range(position - 1, position + 2):
            if _is_breather(scores, q):
                found = true
        _expect(found, "a breather exists in window %d-%d" % [position - 1, position + 1])

    # Ramp (QA checklist L4): board i is a spike when its effort exceeds max(1.25 * next,
    # next + 1), where next is the largest effort among the five boards after it.
    var ramp_spikes: int = 0
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next_max: int = 0
        for k in range(i + 1, i + 6):
            next_max = maxi(next_max, int(scores[k]))
        var score_i: int = int(scores[i])
        if float(score_i) > maxf(1.25 * float(next_max), float(next_max + 1)):
            ramp_spikes += 1
            worst_ratio = maxf(worst_ratio, float(score_i) / float(maxi(next_max, 1)))
            print("takuzu-lab ramp spike at board %d: %d vs next max %d" % [i + 1, score_i, next_max])
    print("ramp spikes=%d worst_ratio=%.2f" % [ramp_spikes, worst_ratio])
    _expect(ramp_spikes == 0, "no ramp spikes (%d found)" % ramp_spikes)

    if failures == 0:
        print("PASS: breather checks=%d failures=%d" % [checks, failures])
        quit(0)
    else:
        print("FAIL: breather checks=%d failures=%d" % [checks, failures])
        quit(1)
