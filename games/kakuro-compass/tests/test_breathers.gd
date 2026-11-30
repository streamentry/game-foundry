extends SceneTree
## Breather rule for the board order (boards 9, 18, ..., 108). The score is the same formula as
## tools/levelgen/kakuro-compass.py difficulty():
##   score = 1000 * (open squares + links) + 10 * longest run + total of clue targets
## where links = sum over runs of (run length - 1).
## A breather is a board whose score is below the average of the 4 boards before it
## and below the board right after it. The rule needs one breather in each window.

const Factory = preload("res://scripts/level_factory.gd")

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

## Score of one board, computed from its mask and clue list only.
func _score(entry: Dictionary) -> int:
    var mask: Array = entry["mask"]
    var n: int = mask.size()
    var open_n: int = 0
    for row in mask:
        open_n += str(row).count(".")
    var links: int = 0
    var longest: int = 0
    var total: int = 0
    for clue in entry["clues"]:
        var dr: int = 0 if str(clue[0]) == "A" else 1
        var dc: int = 1 - dr
        var r: int = int(clue[1])
        var c: int = int(clue[2])
        var length: int = 0
        while r < n and c < n and str(mask[r][c]) == ".":
            length += 1
            r += dr
            c += dc
        links += length - 1
        longest = maxi(longest, length)
        total += int(clue[3])
    return 1000 * (open_n + links) + 10 * longest + total

## board is 1-based. Compares 4 * score with the sum of the 4 before it, so no rounding.
func _is_breather(scores: Array, board: int) -> bool:
    var prev_sum: int = scores[board - 5] + scores[board - 4] + scores[board - 3] + scores[board - 2]
    var own: int = scores[board - 1]
    return own * 4 < prev_sum and own < scores[board]

func _initialize() -> void:
    var scores: Array = []
    for i in range(Factory.COUNT):
        scores.append(_score(Factory.FIXTURES[i]))
    expect(scores.size() == Factory.COUNT, "%d boards are scored" % Factory.COUNT)

    for i in range(scores.size()):
        print("board %2d  %-16s score %d" % [i + 1, str(Factory.FIXTURES[i]["name"]), scores[i]])

    var easier: int = 0
    for s in scores:
        if int(s) < int(scores[0]):
            easier += 1
    expect(easier <= 2, "board 1 is among the 3 easiest boards (%d boards are easier)" % easier)

    var windows: Array = []
    for board in range(9, Factory.COUNT, 9):
        windows.append([board - 1, board + 1])
    for window in windows:
        var found: Array = []
        for board in range(window[0], window[1] + 1):
            if _is_breather(scores, board):
                found.append(board)
        expect(found.size() > 0,
            "a breather exists in boards %d-%d" % [window[0], window[1]])
        print("window %d-%d breathers: %s" % [window[0], window[1], str(found)])

    print("Kakuro breathers: %d boards, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
