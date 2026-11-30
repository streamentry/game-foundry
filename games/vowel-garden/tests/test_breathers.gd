extends SceneTree
## Breather boards (QA checklist L6) for Vowel Garden.
## Difficulty matches tools/levelgen/vowel-garden.py difficulty(): blanks, plus words
## with more than one accepted fill, plus words of 6 or more letters. Ties break by name.
## Board 1 is among the 3 easiest. Each window 8-10, 17-19, ..., 116-118 (every ninth board up to
## COUNT) holds a breather: a board easier than the four boards before it and than the board after it.
const Factory = preload("res://scripts/level_factory.gd")
const Words = preload("res://scripts/accept_words.gd")
const VOWELS: String = "AEIOU"
const LONG_WORD: int = 6
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109], [116, 118]]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _fits(token: String, word: String) -> bool:
    if token.length() != word.length():
        return false
    for i in range(token.length()):
        var t: String = token.substr(i, 1)
        var w: String = word.substr(i, 1)
        if t == "_":
            if VOWELS.find(w) < 0:
                return false
        elif t != w:
            return false
    return true


func _score(level: Dictionary, words: PackedStringArray) -> int:
    var pattern: String = str(level["pattern"])
    var score: int = pattern.count("_")
    for token in pattern.split(" ", false):
        var fills: int = 0
        for word in words:
            if _fits(token, word):
                fills += 1
        if fills > 1:
            score += 1
        if token.length() >= LONG_WORD:
            score += 1
    return score


func _initialize() -> void:
    var words: PackedStringArray = Words.TEXT.replace("\n", " ").split(" ", false)
    var count: int = Factory.COUNT
    var scores: Array = []
    for i in range(count):
        var board: Dictionary = Factory.make(i)
        scores.append(_score(board, words))
        print("board %2d  score %2d  %s" % [i + 1, scores[i], str(board["name"])])

    var first_name: String = str(Factory.make(0)["name"])
    var easier: int = 0
    for i in range(1, count):
        var other: String = str(Factory.make(i)["name"])
        if scores[i] < scores[0] or (scores[i] == scores[0] and other < first_name):
            easier += 1
    expect(easier < 3, "board 1 (%s) is among the 3 easiest (%d boards are easier)" % [first_name, easier])

    for window in WINDOWS:
        var found: int = -1
        for p in range(window[0], window[1] + 1):
            if p - 4 < 1 or p + 1 > count:
                continue
            var before: float = 0.0
            for k in range(p - 4, p):
                before += float(scores[k - 1])
            before /= 4.0
            if float(scores[p - 1]) < before and scores[p - 1] < scores[p]:
                found = p
                break
        expect(found > 0, "window %d-%d holds a breather" % [window[0], window[1]])
        if found > 0:
            print("breather: board %d (score %d) in window %d-%d" % [found, scores[found - 1], window[0], window[1]])

    # Ramp (QA L4): no board is a spike, i.e. harder than max(1.25 * next, next + 1),
    # where next is the maximum score of the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for z in range(count - 5):
        var next_max: float = 0.0
        for k in range(z + 1, z + 6):
            next_max = maxf(next_max, float(scores[k]))
        var here: float = float(scores[z])
        if here > maxf(1.25 * next_max, next_max + 1.0):
            spikes += 1
            print("spike: board %d (score %d) before next max %d" % [z + 1, scores[z], next_max])
        if next_max > 0.0:
            worst = maxf(worst, here / next_max)
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst])
    expect(spikes == 0, "ramp: no board is much harder than the five after it (%d spikes)" % spikes)

    print("Breathers: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
