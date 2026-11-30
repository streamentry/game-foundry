extends SceneTree
## Breather boards (QA checklist L6). A board's difficulty score is read from its
## reference paths, the same formula as tools/levelgen/word-search-shores.py
## `board_score()`: per word, direction (across 1, down 2, diagonal 3), +2 when the
## word reads backwards (leftwards or upwards), and 6 minus its length; plus one per
## cell shared by two words. Board 1 must be among the 3 easiest of band 1 (boards
## 1-20). Each breather slot (every 9th board: 9, 18, ..., 180 for 180 boards) must
## score below the mean of the four boards before it and below the board after it
## (the last board has no board after, so only the first check applies there).
## Compared as 4 * score < sum.
const Factory = preload("res://scripts/level_factory.gd")

const SIZE: int = 6
const BREATHER_STEP: int = 9
const BAND_ONE_END: int = 20

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _score(index: int) -> int:
    var board: Dictionary = Factory.make(index)
    var paths: Array = Factory.reference_paths(index)
    var words: Array = board["words"]
    var total: int = 0
    for i in range(words.size()):
        var path: Array = paths[i]
        var first: int = int(path[0])
        var last: int = int(path[path.size() - 1])
        var row_step: int = floori(float(last) / SIZE) - floori(float(first) / SIZE)
        var col_step: int = (last % SIZE) - (first % SIZE)
        var direction: int = 1
        if row_step != 0:
            direction = 2 if col_step == 0 else 3
        var backwards: bool = col_step < 0 or (col_step == 0 and row_step < 0)
        total += direction + (2 if backwards else 0) + (6 - String(words[i]).length())
    for i in range(paths.size()):
        for j in range(i + 1, paths.size()):
            for cell in paths[i]:
                if paths[j].has(cell):
                    total += 1
    return total


func _is_breather(scores: Array, number: int) -> bool:
    var b: int = number - 1
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    if 4 * int(scores[b]) >= before:
        return false
    return b + 1 >= scores.size() or int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = []
    for index in range(Factory.COUNT):
        scores.append(_score(index))
    print("word-search-shores difficulty scores (board: score): " + ", ".join(
        PackedStringArray(range(scores.size()).map(func(i): return "%d: %d" % [i + 1, scores[i]]))))

    var band_one: Array = scores.slice(0, BAND_ONE_END)
    band_one.sort()
    expect(int(scores[0]) <= int(band_one[2]),
        "board 1 is among the 3 easiest of band 1 (score %d)" % int(scores[0]))
    expect(Factory.COUNT == 180, "180 boards are scored")

    var breathers: Array = []
    for number in range(BREATHER_STEP, Factory.COUNT + 1, BREATHER_STEP):
        breathers.append(number)
    var found: Array = []
    for number in breathers:
        var is_breather: bool = _is_breather(scores, number)
        expect(is_breather, "board %d is a breather (score %d)" % [number, int(scores[number - 1])])
        if is_breather:
            found.append(number)
    # Ramp (QA L4): no board is a spike, i.e. harder than max(1.25 * next, next + 1),
    # where next is the maximum score of the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for z in range(Factory.COUNT - 5):
        var next_max: int = 0
        for k in range(z + 1, z + 6):
            next_max = maxi(next_max, int(scores[k]))
        var here: int = int(scores[z])
        if float(here) > maxf(1.25 * next_max, next_max + 1.0):
            spikes += 1
            print("spike: board %d (score %d) before next max %d" % [z + 1, here, next_max])
        if next_max > 0:
            worst = maxf(worst, float(here) / next_max)
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst])
    expect(spikes == 0, "ramp: no board is much harder than the five after it (%d spikes)" % spikes)
    print("word-search-shores breathers found at boards: %s" % str(found))
    print("Word Search Shores breathers: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
