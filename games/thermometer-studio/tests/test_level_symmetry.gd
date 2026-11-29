extends SceneTree
## No duplicate boards (QA checklist L3). A thermometer board is the same puzzle when
## one of the eight rotations or reflections of the 4 x 4 square maps its tubes onto
## another board's tubes and carries its row and column totals along with them. Tubes
## are interchangeable, so their order is sorted away; each tube keeps its bulb end,
## because the bulb is where liquid starts. Each board gets the smallest key over the
## eight symmetries. All COUNT keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Where cell (r, c) goes under symmetry t (same eight maps as the square-grid games).
func _map(r: int, c: int, t: int) -> Array:
    var last: int = 3
    var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return maps[t]


func _cell_under(cell: int, t: int) -> int:
    var m: Array = _map(int(cell / 4), cell % 4, t)
    return int(m[0]) * 4 + int(m[1])


## Applies symmetry t to a whole board: tubes move, and each row or column total moves
## to the row or column its cells land in.
func _transform(board: Dictionary, t: int) -> Dictionary:
    var tubes: Array = []
    for tube in board["tubes"]:
        tubes.append([_cell_under(int(tube[0]), t), _cell_under(int(tube[1]), t)])
    var rows: Array = [0, 0, 0, 0]
    var cols: Array = [0, 0, 0, 0]
    for line in range(8):
        var total: int = int(board["rows"][line]) if line < 4 else int(board["cols"][line - 4])
        var image_rows: Dictionary = {}
        var image_cols: Dictionary = {}
        for k in range(4):
            var cell: int = line * 4 + k if line < 4 else k * 4 + (line - 4)
            var m: Array = _map(int(cell / 4), cell % 4, t)
            image_rows[int(m[0])] = true
            image_cols[int(m[1])] = true
        if image_rows.size() == 1:
            rows[int(image_rows.keys()[0])] = total
        else:
            cols[int(image_cols.keys()[0])] = total
    return {"tubes": tubes, "rows": rows, "cols": cols}


func _key(board: Dictionary) -> String:
    var pairs: Array = []
    for tube in board["tubes"]:
        pairs.append("%d>%d" % [int(tube[0]), int(tube[1])])
    pairs.sort()
    return "%s|%s|%s" % [",".join(pairs), str(board["rows"]), str(board["cols"])]


func _canonical(board: Dictionary) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _key(_transform(board, t))
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board)
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: a board moved by any symmetry has the same canonical key, so the check
    # really compares boards up to symmetry rather than by exact layout.
    var sample: Dictionary = Factory.make(0)
    for t in range(8):
        expect(_canonical(_transform(sample, t)) == _canonical(sample),
            "symmetry %d leaves the canonical key of level 1 unchanged" % t)
    print("thermometer level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
