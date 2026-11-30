extends SceneTree
## Breather boards (QA checklist L6). Every 9th board (within one board) is easier than the
## boards around it. The windows run to the last board.
## Difficulty mirrors tools/levelgen/odd-bloom.py difficulty():
## count * 1000 + subtle * 10 + variety, where subtle = 100 - gap * 100 / span and variety counts
## fields where the distractor flowers differ from the default motif. Higher is harder.

const Factory = preload("res://scripts/pattern_factory.gd")

const SPANS: Dictionary = {"petals": 5, "rings": 1, "leaves": 3, "style": 1, "mark": 1}
const DEFAULT_MOTIF: Dictionary = {"petals": 5, "rings": 1, "leaves": 1, "style": 0, "mark": 0}

var checks: int = 0
var failures: int = 0
var scores: Array[int] = []
var counts: Array[int] = []


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _difficulty(level: Dictionary) -> int:
    var typical: Dictionary = (level.get("base", DEFAULT_MOTIF) as Dictionary).duplicate(true)
    var field: String = level["field"]
    typical[field] = int(level["usual"])
    var gap: int = absi(int(level["usual"]) - int(level["different"]))
    var subtle: int = 100 - floori(float(gap * 100) / float(SPANS[field]))
    var variety: int = 0
    for f in Factory.FIELDS:
        if int(typical[f]) != int(DEFAULT_MOTIF[f]):
            variety += 1
    return int(level["count"]) * 1000 + subtle * 10 + variety


## Breather rule: lower than the mean of up to four earlier boards of the same size, and lower
## than the next board when that board is the same size (board-size boundaries are not compared).
func _is_breather(index: int) -> bool:
    var prior: Array[int] = []
    for q in range(maxi(0, index - 4), index):
        if counts[q] == counts[index]:
            prior.append(scores[q])
    if prior.is_empty():
        return false
    var total: int = 0
    for value in prior:
        total += value
    var mean_prior: float = float(total) / prior.size()
    if not float(scores[index]) < mean_prior:
        return false
    if index + 1 < counts.size() and counts[index + 1] == counts[index]:
        return scores[index] < scores[index + 1]
    return true


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.LEVELS[i]
        scores.append(_difficulty(level))
        counts.append(int(level["count"]))
    print("effort per board: %s" % str(scores))

    var ranked: Array = []
    for i in range(scores.size()):
        ranked.append([scores[i], i])
    ranked.sort()
    var board_one_rank: int = -1
    for rank in range(ranked.size()):
        if int(ranked[rank][1]) == 0:
            board_one_rank = rank
    expect(board_one_rank >= 0 and board_one_rank < 3,
        "board 1 is among the 3 easiest (rank %d)" % (board_one_rank + 1))

    # One window around every 9th board (9k - 1 to 9k + 1), up to the last board.
    var windows: Array = []
    for k in range(1, Factory.COUNT / 9 + 1):
        windows.append([9 * k - 1, mini(9 * k + 1, Factory.COUNT)])
    for window in windows:
        var found: Array[int] = []
        for board in range(window[0], window[1] + 1):
            if _is_breather(board - 1):
                found.append(board)
        expect(not found.is_empty(), "a breather exists in boards %d-%d" % [window[0], window[1]])
        print("window %d-%d breathers: %s" % [window[0], window[1], found])
        for board in found:
            print("  board %d score %d (count %d)" % [board, scores[board - 1], counts[board - 1]])

    print("Odd Bloom breathers: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
