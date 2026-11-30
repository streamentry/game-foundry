extends SceneTree
## No duplicate boards (QA checklist L3) and clean, reused-once-in-a-while word content (L10).
##
## L3: two boards are the same puzzle when they share a card set, or when their
## reference squares hold the same words under a rotation or reflection of the square.
## A word square's transpose is the same square, so it is covered by the same key.
## Letters are not interchangeable labels here, so no relabelling is applied, and no
## digits appear. Every board's card key and square key must be distinct.
##
## L10: no word appears in the reference squares of more than 3 boards (reuse cap),
## and no card is on the offensive blocklist below, read forwards or backwards.
const Factory = preload("res://scripts/level_factory.gd")

## Short blocklist of offensive words. Checked as whole cards, forwards and backwards.
const BLOCKLIST: Array = ["ASS", "DAMN", "HELL", "CRAP", "PISS", "SHIT", "FUCK", "DICK",
    "COCK", "SLUT", "BITCH", "RAPE", "NAZI", "SEXY", "NUDE", "KILL",
	"DUDE", "GUY", "GUYS", "YEAH", "SWOT", "LIAR", "LEER", "COPS", "GODS", "AMEN", "BOT"]
const REUSE_CAP: int = 3

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Letters of the reference square, row by row (row r holds the word for row r+1).
func _letters(board: Dictionary) -> Array:
    var size: int = int(board["size"])
    var answer: Array = Factory.reference_solution(int(board["index"]))
    var out: Array = []
    out.resize(size * size)
    for r in range(size):
        var word: String = str(board["words"][int(answer[r]) - 1])
        for c in range(size):
            out[r * size + c] = word.substr(c, 1)
    return out


## The eight rotations and reflections of a square grid, as a permutation of cells.
func _transform(cells: Array, n: int, t: int) -> Array:
    var out: Array = []
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = i / n
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = cells[i]
    return out


## Sorted row words of a grid, joined: the word set of the square.
func _row_set(cells: Array, n: int) -> String:
    var rows: Array = []
    for r in range(n):
        var word: String = ""
        for c in range(n):
            word += str(cells[r * n + c])
        rows.append(word)
    rows.sort()
    return ",".join(rows)


## Smallest row-set key over all eight symmetries of the square.
func _square_key(cells: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _row_set(_transform(cells, n, t), n)
        if best == "" or key < best:
            best = key
    return best


func _card_key(board: Dictionary) -> String:
    var cards: Array = board["words"].duplicate()
    cards.sort()
    return "%d:%s" % [int(board["size"]), ",".join(cards)]


func _reversed(word: String) -> String:
    var out: String = ""
    for i in range(word.length()):
        out = word.substr(i, 1) + out
    return out


func _initialize() -> void:
    var square_keys: Dictionary = {}
    var card_keys: Dictionary = {}
    var reuse: Dictionary = {}
    var offensive: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        board["index"] = index
        var n: int = int(board["size"])
        var key: String = _square_key(_letters(board), n)
        expect(not square_keys.has(key), "level %d repeats the square of level %d under rotation or reflection"
            % [index + 1, int(square_keys.get(key, -1)) + 1])
        square_keys[key] = index

        var cards: String = _card_key(board)
        expect(not card_keys.has(cards), "level %d has the same card set as level %d"
            % [index + 1, int(card_keys.get(cards, -1)) + 1])
        card_keys[cards] = index

        # Reuse: each word counts once per board whose reference square holds it.
        var answer: Array = Factory.reference_solution(index)
        var seen: Dictionary = {}
        for r in range(n):
            seen[str(board["words"][int(answer[r]) - 1])] = true
        for word in seen:
            reuse[word] = int(reuse.get(word, 0)) + 1

        for word in board["words"]:
            var w: String = str(word)
            if BLOCKLIST.has(w) or BLOCKLIST.has(_reversed(w)):
                offensive.append("level %d: %s" % [index + 1, w])

    expect(square_keys.size() == Factory.COUNT, "%d distinct square keys" % square_keys.size())
    expect(card_keys.size() == Factory.COUNT, "%d distinct card sets" % card_keys.size())

    var worst_word: String = ""
    var worst: int = 0
    for word in reuse:
        if int(reuse[word]) > worst:
            worst = int(reuse[word])
            worst_word = word
    expect(worst <= REUSE_CAP, "no word in more than %d reference squares (%s in %d)"
        % [REUSE_CAP, worst_word, worst])
    expect(offensive.is_empty(), "no offensive card (%s)" % ", ".join(offensive))

    # Sanity: a rotated copy of a square maps to the same key, so the key is a true symmetry.
    var sample: Dictionary = Factory.make(0)
    sample["index"] = 0
    var cells: Array = _letters(sample)
    expect(_square_key(_transform(cells, 3, 1), 3) == _square_key(cells, 3),
        "a rotated square has the same key")

    print("word-square level symmetry and content: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
