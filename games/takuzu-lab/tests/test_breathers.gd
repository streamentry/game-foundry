extends SceneTree
## Breather boards (QA checklist L6). Score per board, computed here from the raw level
## data: size * 100 + blank cells (same formula as tools/levelgen/takuzu-lab.py). Checks:
## board 1 is among the 3 easiest; each breather at 9, 18, 27, 36, 45, 54 is below the
## average of the 4 boards before it and below the board after it; and every window
## 8-10, 17-19, 26-28, 35-37, 44-46, 53-55 holds a breather.

const LevelData = preload("res://scripts/level_data.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55]]

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _score(entry: Array) -> int:
    var size: int = int(entry[1])
    var blanks: int = 0
    for ch in str(entry[2]):
        if ch == ".":
            blanks += 1
    return size * 100 + blanks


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
    var entries: Array = LevelData.LEVELS
    _expect(entries.size() == 60, "60 levels in the data table")

    var scores: Array = []
    for entry in entries:
        scores.append(_score(entry))
    print("breather scores: " + str(scores))

    # Board 1 is among the 3 easiest boards of its size band (4x4 band is positions 1-12).
    var band: Array = []
    for i in range(12):
        band.append([scores[i], i + 1])
    band.sort()
    var board_one_rank: int = -1
    for rank in range(band.size()):
        if band[rank][1] == 1:
            board_one_rank = rank
    _expect(board_one_rank >= 0 and board_one_rank < 3, "board 1 is among the 3 easiest (rank %d)" % board_one_rank)

    # Each window holds a breather, and the fixed breather positions satisfy the rule.
    for window in WINDOWS:
        var found: bool = false
        for p in range(window[0], window[1] + 1):
            if _is_breather(scores, p):
                found = true
        _expect(found, "a breather exists in window %d-%d" % [window[0], window[1]])

    for p in [9, 18, 27, 36, 45, 54]:
        _expect(_is_breather(scores, p), "position %d is a breather (score %d)" % [p, scores[p - 1]])
        print("breather at %d: score %d, prior mean %.2f, next %d" % [
            p, scores[p - 1],
            (scores[p - 5] + scores[p - 4] + scores[p - 3] + scores[p - 2]) / 4.0,
            scores[p],
        ])

    if failures == 0:
        print("PASS: breather checks=%d failures=%d" % [checks, failures])
        quit(0)
    else:
        print("FAIL: breather checks=%d failures=%d" % [checks, failures])
        quit(1)
