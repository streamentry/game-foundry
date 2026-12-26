extends SceneTree
## Big pyramids save: validation of odd input, pure updates, next open board and a disk round trip.
const Rules = preload("res://scripts/big_rules.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Progress = preload("res://scripts/big_progress.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    Progress.clear_all()
    _fresh_and_validation()
    _pure_updates()
    _next_open()
    _disk()
    Progress.clear_all()
    print("test_big_progress checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _fresh_and_validation() -> void:
    var fresh: Dictionary = Progress.fresh()
    expect(fresh == {"version": 1, "board": 0, "entries": {}, "solved": []}, "fresh shape")
    expect(Progress.validated("nope") == fresh, "non-dictionary is fresh")
    expect(Progress.validated({"version": 2, "board": 5}) == fresh, "other version is fresh")
    expect(Progress.validated({"version": 1, "board": 99})["board"] == 0, "board out of range dropped")
    expect(Progress.validated({"version": 1, "board": NAN})["board"] == 0, "NaN board dropped")
    expect(Progress.validated({"version": 1, "board": 3.0})["board"] == 3, "float board accepted")
    expect(Progress.validated({"version": 1, "board": 1e300})["board"] == 0, "huge board dropped")
    var solution: Array = Factory.reference_solution(0)
    var bad := {"version": 1, "board": 0, "entries": {
        "0": solution,
        "1": [1, 2, 3],
        "2": [NAN, 1, 1, 1, 1],
        "3": [1000, 1, 1, 1, 1],
        "4": [10, 1, 1, 1, 1],
        "5": "text",
        "abc": solution,
        "-1": solution,
        "60": solution,
    }, "solved": [0, 0, 1, 2, 999, -4, "x", NAN]}
    var state: Dictionary = Progress.validated(bad)
    expect(state["entries"].has("0") and not state["entries"].has("1"), "only valid entries kept")
    expect(not state["entries"].has("2") and not state["entries"].has("3") and not state["entries"].has("4"), "NaN, huge and bottom 10 dropped")
    expect(not state["entries"].has("abc") and not state["entries"].has("-1") and not state["entries"].has("60"), "bad keys dropped")
    expect(state["solved"] == [0, 1, 2], "solved keeps real boards once, also those being played again")
    var floats: Array = []
    for v in solution:
        floats.append(float(v))
    var from_json := {"version": 1, "board": 0, "entries": {"0": floats}, "solved": [0.0]}
    expect(Progress.validated(from_json)["solved"] == [0], "JSON floats accepted")
    expect(Progress.validated({"version": 1, "board": 0, "entries": {"0": floats}, "solved": "lost"})["solved"] == [0], "finished stones count when the solved list is damaged")


func _pure_updates() -> void:
    var state: Dictionary = Progress.fresh()
    var snapshot: Dictionary = state.duplicate(true)
    var blank: Array = Progress.entries_for(state, 0)
    expect(blank == Rules.blank(Factory.make(0)), "blank when nothing saved")
    var next: Dictionary = Progress.with_entries(state, 0, Factory.reference_solution(0))
    expect(state == snapshot, "input state is not changed")
    expect(Progress.is_solved(next, 0) and not Progress.is_solved(state, 0), "completing marks solved in the new state")
    var invalid: Dictionary = Progress.with_entries(next, 0, [1, 2, 3])
    expect(Progress.is_solved(invalid, 0), "solved never un-marks")
    var wrong := Factory.reference_solution(1).duplicate()
    var open := 0
    while Rules.clues(Factory.make(1)).has(open):
        open += 1
    wrong[open] = int(wrong[open]) % 9 + 1
    var same: Dictionary = Progress.with_entries(state, 1, wrong)
    expect(not Progress.is_solved(same, 1), "wrong stones do not mark solved")
    expect(Progress.entries_for(same, 1) == wrong, "wrong stones are kept as written")


func _next_open() -> void:
    var state: Dictionary = Progress.fresh()
    expect(Progress.next_open(state, 0) == 1, "next open after board 0")
    expect(Progress.next_open(state, 59) == 0, "wraps round after board 59")
    expect(Progress.next_open(state, -1) == 0, "first board from -1")
    for i in range(Factory.COUNT):
        state = Progress.with_entries(state, i, Factory.reference_solution(i))
    expect(state["solved"].size() == Factory.COUNT, "all sixty solved")
    expect(Progress.next_open(state, 4) == -1, "-1 when all are solved")
    var some: Dictionary = Progress.fresh()
    some["solved"] = [1, 2]
    expect(Progress.next_open(some, 0) == 3, "skips solved boards")
    some["solved"] = [1]
    expect(Progress.next_open(some, 0) == 2, "skips a single solved board")


func _disk() -> void:
    var state: Dictionary = Progress.with_entries(Progress.fresh(), 2, Factory.reference_solution(2))
    expect(Progress.save(state), "save succeeds")
    expect(Progress.load_saved() == Progress.validated(state), "round trip")
    var file := FileAccess.open(Progress.PATH, FileAccess.WRITE)
    file.store_string("{not json")
    file.close()
    expect(Progress.load_saved() == Progress.fresh(), "broken file loads as fresh")
    var odd := FileAccess.open(Progress.PATH, FileAccess.WRITE)
    odd.store_string("[1, 2]")
    odd.close()
    expect(Progress.load_saved() == Progress.fresh(), "list file loads as fresh")
