extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## rectangle placements a full exact-cover search tries (no early stop). At each node the
## open clue with the fewest legal rectangles is chosen, ties to the lower clue index. This
## is the same count as tools/levelgen/shikaku-garden.py difficulty().
## Board sizes ascend in bands (4, 5, 6, 7). Board 1 must be among the 3 easiest. Each
## window 9k-1..9k+1 (k = 1..11: 8-10, 17-19, ..., 98-100) must hold a breather: a board
## scoring below the mean of the up to four same-band boards before it, and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var count: int = 0
var errors: int = 0
var tries: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _rect_mask(n: int, rect: Array) -> int:
    var mask: int = 0
    for r in range(int(rect[0]), int(rect[0]) + int(rect[2])):
        for c in range(int(rect[1]), int(rect[1]) + int(rect[3])):
            mask |= 1 << (r * n + c)
    return mask


## Number of clues whose cell lies inside rect.
func _holding(clues: Array, rect: Array) -> int:
    var found: int = 0
    for clue in clues:
        var r: int = int(clue[0])
        var c: int = int(clue[1])
        if r >= rect[0] and r < rect[0] + rect[2] and c >= rect[1] and c < rect[1] + rect[3]:
            found += 1
    return found


## For each clue, the bit masks of every rectangle of the right area holding only that clue.
func _options(n: int, clues: Array) -> Array:
    var options: Array = []
    for clue in clues:
        var r: int = int(clue[0])
        var c: int = int(clue[1])
        var area: int = int(clue[2])
        var masks: Array = []
        for height in range(1, n + 1):
            if area % height != 0:
                continue
            var width: int = area / height
            if width > n:
                continue
            for row in range(maxi(0, r - height + 1), mini(r, n - height) + 1):
                for col in range(maxi(0, c - width + 1), mini(c, n - width) + 1):
                    var rect: Array = [row, col, height, width]
                    if _holding(clues, rect) == 1:
                        masks.append(_rect_mask(n, rect))
        options.append(masks)
    return options


func _search(options: Array, clue_count: int, assigned: Dictionary, used: int) -> void:
    if assigned.size() == clue_count:
        return
    var best_index: int = -1
    var best: Array = []
    for i in range(clue_count):
        if assigned.has(i):
            continue
        var legal: Array = []
        for m in options[i]:
            if (int(m) & used) == 0:
                legal.append(m)
        if legal.is_empty():
            return
        if best_index == -1 or legal.size() < best.size():
            best_index = i
            best = legal
    var next_assigned: Dictionary = assigned.duplicate()
    next_assigned[best_index] = true
    tries += best.size()
    for m in best:
        _search(options, clue_count, next_assigned, used | int(m))


func _difficulty(board: Dictionary) -> int:
    var n: int = int(board["size"])
    var clues: Array = board["clues"]
    tries = 0
    _search(_options(n, clues), clues.size(), {}, 0)
    return tries


## A breather at 0-based index b: below the mean of the up to four same-band boards before it
## (4 * score < sum; fewer when the band is shorter) and below the board after it.
func _is_breather(scores: Array, sizes: Array, b: int) -> bool:
    if b + 1 >= scores.size() or int(sizes[b + 1]) != int(sizes[b]):
        return false
    var first: int = b
    while first > 0 and int(sizes[first - 1]) == int(sizes[b]) and b - first < 4:
        first -= 1
    var before_count: int = b - first
    if before_count <= 0:
        return false
    var total: int = 0
    for k in range(first, b):
        total += int(scores[k])
    return int(scores[b]) * before_count < total and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = []
    var sizes: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        scores.append(_difficulty(board))
        sizes.append(int(board["size"]))
    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("shikaku-garden difficulty scores (board: placements tried): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    for i in range(1, sizes.size()):
        expect(int(sizes[i]) >= int(sizes[i - 1]), "board sizes ascend at board %d" % (i + 1))

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("shikaku-garden breathers found at boards: %s" % str(found))

    print("shikaku-garden breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
