extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is its decoy
## cards + alternative valid squares among its cards + rare letters (Q, X, Z, J, K, V
## count 1 each over all shown cards). The same formula is `difficulty()` in
## tools/levelgen/word-square-studio.py. Board 1 must be among the 3 easiest, and each
## window 9k-1 to 9k+1 (k = 1..21, boards 8-10 up to 188-190) must hold a breather: a board scoring
## below the mean of the four boards before it (same band) and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")

const RARE: String = "QXZJKV"
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109], [116, 118], [125, 127], [134, 136], [143, 145], [152, 154], [161, 163], [170, 172], [179, 181], [188, 190]]

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Decoys + alternative squares (every symmetric placement beyond the one solution)
## + rare letters over all shown cards.
func _difficulty(puzzle: Dictionary) -> int:
    var size: int = int(puzzle["size"])
    var cards: Array = puzzle["words"]
    var decoys: int = cards.size() - size
    var alternatives: int = Rules.count_solutions(puzzle, 1000) - 1
    var rare: int = 0
    for word in cards:
        for ch in str(word):
            if RARE.find(ch) != -1:
                rare += 1
    return decoys + alternatives + rare


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(_difficulty(Factory.make(index)))
    return out


## A breather at 0-based index `b`: in the same band as the four before it and the one
## after it, strictly below their mean (4 * s < sum) and strictly below the next board.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    var size: int = int(Factory.make(b)["size"])
    for k in range(b - 4, b + 2):
        if int(Factory.make(k)["size"]) != size:
            return false
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = _scores()
    var listing: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listing.append("%d: %d" % [i + 1, int(scores[i])])
    print("word-square difficulty scores (board: score): " + ", ".join(listing))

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
    print("word-square breathers found at boards: %s" % str(found))

    print("word-square breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
