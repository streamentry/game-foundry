extends SceneTree
## Rules for Big pyramids: indexing, validation, the three steps, the independent count and complete().
const Rules = preload("res://scripts/big_rules.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    _indexing()
    _validation()
    _steps_and_solve()
    _count_and_complete()
    print("test_big_rules checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _level(n: int, pairs: Array) -> Dictionary:
    return {"size": n, "clues": pairs}


func _indexing() -> void:
    expect(Rules.count(5) == 15 and Rules.count(6) == 21, "count 15 and 21")
    expect(Rules.row_start(5, 1) == 5 and Rules.row_start(5, 2) == 9 and Rules.row_start(5, 4) == 14, "row starts")
    expect(Rules.row_of(5, 0) == 0 and Rules.row_of(5, 5) == 1 and Rules.row_of(5, 14) == 4, "row_of")
    expect(Rules.row_of(6, 20) == 5 and Rules.row_of(6, 15) == 3, "row_of size 6")
    var tris: Array = Rules.triangles(5)
    expect(tris.size() == 10, "10 triangles on 5")
    expect(tris[0] == [5, 0, 1], "first triangle")
    expect(tris[9] == [14, 12, 13], "top triangle")


func _validation() -> void:
    expect(Rules.valid_level(_level(5, [[0, 1]])), "simple level valid")
    expect(not Rules.valid_level(_level(4, [[0, 1]])), "size 4 invalid")
    expect(not Rules.valid_level(_level(5, [[15, 1]])), "position out of range")
    expect(not Rules.valid_level(_level(5, [[0, 10]])), "bottom clue above 9")
    expect(not Rules.valid_level(_level(5, [[0, 1], [0, 2]])), "duplicate position")
    expect(not Rules.valid_level(_level(5, [])), "no clues")
    var full := [1, 2, 3, 4, 5, 3, 5, 7, 9, 8, 12, 16, 20, 28, 48]
    var bottom_clues := _level(5, [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]])
    expect(Rules.valid_entries(bottom_clues, full), "entries accepted")
    var as_floats: Array = []
    for v in full:
        as_floats.append(float(v))
    expect(Rules.valid_entries(bottom_clues, as_floats), "JSON floats accepted")
    var nan_entries := full.duplicate()
    nan_entries[5] = NAN
    expect(not Rules.valid_entries(bottom_clues, nan_entries), "NaN rejected")
    var big := full.duplicate()
    big[5] = 1000
    expect(not Rules.valid_entries(bottom_clues, big), "1000 rejected")
    var bad_bottom := full.duplicate()
    bad_bottom[2] = 10
    expect(not Rules.valid_entries(bottom_clues, bad_bottom), "bottom 10 rejected")
    var moved_clue := full.duplicate()
    moved_clue[0] = 2
    expect(not Rules.valid_entries(bottom_clues, moved_clue), "clue changed rejected")
    expect(not Rules.valid_entries(bottom_clues, full.slice(0, 14)), "short array rejected")
    expect(not Rules.valid_entries(bottom_clues, "nope"), "string rejected")


func _steps_and_solve() -> void:
    var bottom_clues := _level(5, [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]])
    var solved: Dictionary = Rules.solve(bottom_clues)
    expect(bool(solved["solved"]), "bottom-clue board solves")
    expect(solved["steps"].size() == 10, "ten upper stones need ten steps")
    var middle := _level(5, [[0, 1], [2, 3], [9, 8]])
    var step: Dictionary = Rules.next_step(middle, Rules.blank(middle))
    expect(str(step.get("kind", "")) == "middle", "middle is the first step here")
    expect(int(step.get("cell", -1)) == 1 and int(step.get("value", -1)) == 2, "middle writes 2 into the middle stone")
    expect(step.get("numbers", []) == [8, 1, 3, 4, 2], "middle numbers")
    expect(Rules.next_step(middle, [1, 0, 3, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0, 0]).is_empty() == false, "step after the clue set")
    var clean := Rules.solve(_level(5, [[0, 1], [2, 3], [9, 8]]))
    expect(not bool(clean["solved"]), "two bottom stones have no clue, so not solved")


func _count_and_complete() -> void:
    var bottom_clues := _level(5, [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]])
    expect(Rules.count_solutions(bottom_clues) == 1, "fixed bottom gives one solution")
    expect(Rules.count_solutions(_level(5, [[14, 48]])) == 2, "top only: at least two solutions")
    var full := [1, 2, 3, 4, 5, 3, 5, 7, 9, 8, 12, 16, 20, 28, 48]
    expect(Rules.complete(bottom_clues, full), "full solution is complete")
    var wrong := full.duplicate()
    wrong[12] = 19
    expect(not Rules.complete(bottom_clues, wrong), "wrong upper stone is not complete")
    expect(Rules.broken(bottom_clues, wrong).size() == 2, "its own triangle and the top one are broken")
    var gap := full.duplicate()
    gap[14] = 0
    expect(not Rules.complete(bottom_clues, gap), "empty stone is not complete")
    var middle := _level(5, [[0, 1], [2, 3], [9, 8]])
    var hint: Dictionary = Rules.hint(middle, Rules.blank(middle), [1, 2, 3, 4, 5, 3, 5, 7, 9, 8, 12, 16, 20, 28, 48])
    expect(str(hint["kind"]) == "reveal", "hint on the middle board reveals")
    expect(str(hint["reveal_text"]) == "8 − 1 − 3 = 4, and half of that is 2.", "middle reveal sentence")
    expect(str(hint["why"]).begins_with("Take both outer stones"), "why starts with the nudge")
