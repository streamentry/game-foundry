extends SceneTree
## No duplicate clearings (QA checklist L3). A Quiet Camp clearing is its tree cells plus
## its row and column tent counts. Two clearings are the same puzzle when a rotation or
## reflection of the square turns one into the other: the trees move, and each count moves
## with its line (a row can become a column). Tents, grass and blanks are not relabelled,
## and the digits are counts, not interchangeable symbols. Each clearing gets the smallest
## key over the eight symmetries; all keys must be distinct (one per clearing).
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Cell (r, c) under symmetry t: four rotations, two mirrors, transpose and anti-transpose.
func _map(r: int, c: int, last: int, t: int) -> Array:
    var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return maps[t]


## The board after symmetry t: sorted tree cells, and the row and column counts carried
## along their lines. A line of the original maps onto a single row or column of the copy.
func _transform(board: Dictionary, t: int) -> String:
    var n: int = int(board["size"])
    var last: int = n - 1
    var trees: Array = []
    for tree in board["trees"]:
        var cell: Array = _map(int(tree) / n, int(tree) % n, last, t)
        trees.append(int(cell[0]) * n + int(cell[1]))
    trees.sort()
    var new_rows: Array = []
    var new_cols: Array = []
    new_rows.resize(n)
    new_cols.resize(n)
    new_rows.fill(0)
    new_cols.fill(0)
    for line in range(n):
        for pass_index in range(2):
            var counts: Array = board["rows"] if pass_index == 0 else board["cols"]
            var image: Array = []
            for along in range(n):
                var cell: Array = _map(line, along, last, t) if pass_index == 0 \
                    else _map(along, line, last, t)
                image.append(cell)
            var same_row: bool = true
            var same_col: bool = true
            for cell in image:
                same_row = same_row and int(cell[0]) == int(image[0][0])
                same_col = same_col and int(cell[1]) == int(image[0][1])
            if same_row:
                new_rows[int(image[0][0])] = int(counts[line])
            else:
                new_cols[int(image[0][1])] = int(counts[line])
    return "trees=%s rows=%s cols=%s" % [str(trees), str(new_rows), str(new_cols)]


func _canonical(board: Dictionary) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _transform(board, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board)
        expect(not keys.has(key), "clearing %d repeats clearing %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical clearings" % keys.size())

    # Sanity: a board rotated by hand (counts carried along their lines) has the same canonical key.
    var sample: Dictionary = Factory.make(0)
    var n: int = int(sample["size"])
    var rotated: Dictionary = sample.duplicate(true)
    var trees: Array = []
    var rows: Array = []
    var cols: Array = []
    rows.resize(n)
    cols.resize(n)
    for tree in sample["trees"]:
        var cell: Array = _map(int(tree) / n, int(tree) % n, n - 1, 1)
        trees.append(int(cell[0]) * n + int(cell[1]))
    # Rotation by 90 degrees: original column c becomes row c; original row r becomes column n-1-r.
    for line in range(n):
        rows[line] = sample["cols"][line]
        cols[line] = sample["rows"][n - 1 - line]
    rotated["trees"] = trees
    rotated["rows"] = rows
    rotated["cols"] = cols
    expect(_canonical(rotated) == _canonical(sample), "a rotated clearing has the same canonical key")

    print("Quiet Camp level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
