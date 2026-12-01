extends SceneTree
## No duplicate boards (QA checklist L3). Two boards count as the same puzzle when:
##   - one letter grid is another under a rotation or reflection of the square
##     (letters are not interchangeable, so no relabelling is applied), or
##   - they use the same set of three target words.
## Every board must be distinct under both keys. Duplicates found are printed as pairs
## and fail the test; the levels are not changed by this test.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight rotations and reflections of a square grid, as a permutation of cells.
func _transform(letters: String, n: int, t: int) -> String:
    var out := PackedStringArray()
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = int(i / n)
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = letters[i]
    return "".join(out)


func _grid_key(letters: String, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _transform(letters, n, t)
        if best == "" or key < best:
            best = key
    return best


func _word_key(words: Array) -> String:
    var ordered := PackedStringArray()
    for word in words:
        ordered.append(str(word))
    ordered.sort()
    return ",".join(ordered)


func _initialize() -> void:
    var grids: Dictionary = {}
    var word_sets: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var grid_key: String = _grid_key(str(board["letters"]), n)
        expect(not grids.has(grid_key), "level %d repeats the grid of level %d under rotation or reflection"
            % [index + 1, int(grids.get(grid_key, -1)) + 1])
        grids[grid_key] = index
        var words_key: String = _word_key(board["words"])
        expect(not word_sets.has(words_key), "level %d uses the same three words as level %d (%s)"
            % [index + 1, int(word_sets.get(words_key, -1)) + 1, words_key])
        word_sets[words_key] = index
    expect(grids.size() == Factory.COUNT, "%d distinct grids under the eight symmetries" % grids.size())
    expect(word_sets.size() == Factory.COUNT, "%d distinct word sets" % word_sets.size())

    # Sanity: a rotated copy of a grid has the same key.
    var sample: Dictionary = Factory.make(0)
    var rotated: String = _transform(str(sample["letters"]), 6, 1)
    expect(_grid_key(rotated, 6) == _grid_key(str(sample["letters"]), 6),
        "a rotated grid has the same canonical key")
    print("Word Search Shores level symmetry: %d checks, %d failures, %d distinct grids, %d distinct word sets"
        % [checks, failures, grids.size(), word_sets.size()])
    quit(0 if failures == 0 else 1)
