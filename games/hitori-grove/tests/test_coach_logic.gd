extends SceneTree
## Pure logic checks for the first-run coach (scripts/coach.gd).
## Every transition, mark pair, should_show row and text lookup is listed explicitly.
const Coach = preload("res://scripts/coach.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    _test_advance()
    _test_event_for()
    _test_should_show()
    _test_text_for()
    print("COACH LOGIC: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _test_advance() -> void:
    # Expected results written out by hand: [step, event, expected].
    # Steps outside 0..3 are clamped first: -1 behaves as 0, 4 as 3.
    var table := [
        [-1, "shade", 1], [-1, "keep", 0], [-1, "solve", 3], [-1, "skip", 3], [-1, "", 0], [-1, "bogus", 0],
        [0, "shade", 1], [0, "keep", 0], [0, "solve", 3], [0, "skip", 3], [0, "", 0], [0, "bogus", 0],
        [1, "shade", 1], [1, "keep", 2], [1, "solve", 3], [1, "skip", 3], [1, "", 1], [1, "bogus", 1],
        [2, "shade", 2], [2, "keep", 2], [2, "solve", 3], [2, "skip", 3], [2, "", 2], [2, "bogus", 2],
        [3, "shade", 3], [3, "keep", 3], [3, "solve", 3], [3, "skip", 3], [3, "", 3], [3, "bogus", 3],
        [4, "shade", 3], [4, "keep", 3], [4, "solve", 3], [4, "skip", 3], [4, "", 3], [4, "bogus", 3],
    ]
    for row in table:
        var got: int = Coach.advance(row[0], row[1])
        expect(got == row[2], "advance(%d, \"%s\") = %d, expected %d" % [row[0], row[1], got, row[2]])
    expect(table.size() == 36, "advance table covers 6 steps x 6 events")


func _test_event_for() -> void:
    # [old_mark, new_mark, solved_now, expected]; marks 0 = none, 1 = shade, 2 = keep.
    var table := [
        [0, 0, false, ""], [0, 1, false, "shade"], [0, 2, false, "keep"],
        [1, 0, false, ""], [1, 1, false, ""], [1, 2, false, "keep"],
        [2, 0, false, ""], [2, 1, false, "shade"], [2, 2, false, ""],
        [0, 0, true, "solve"], [0, 1, true, "solve"], [0, 2, true, "solve"],
        [1, 0, true, "solve"], [1, 1, true, "solve"], [1, 2, true, "solve"],
        [2, 0, true, "solve"], [2, 1, true, "solve"], [2, 2, true, "solve"],
    ]
    for row in table:
        var got: String = Coach.event_for(row[0], row[1], row[2])
        expect(got == row[3], "event_for(%d, %d, %s) = \"%s\", expected \"%s\"" % [row[0], row[1], str(row[2]), got, row[3]])
    expect(table.size() == 18, "event_for table covers 3x3 mark pairs x solved true/false")


func _test_should_show() -> void:
    # [coach_done, level_index, in_daily, expected]
    var table := [
        [false, 0, false, true],
        [false, 0, true, false],
        [false, 1, false, false],
        [false, 1, true, false],
        [false, 2, false, false],
        [true, 0, false, false],
        [true, 0, true, false],
        [true, 1, false, false],
        [true, 2, true, false],
    ]
    for row in table:
        var got: bool = Coach.should_show(row[0], row[1], row[2])
        expect(got == row[3], "should_show(%s, %d, %s) = %s, expected %s" % [str(row[0]), row[1], str(row[2]), str(got), str(row[3])])


func _test_text_for() -> void:
    for step in [0, 1, 2]:
        var text: String = Coach.text_for(step)
        expect(not text.is_empty(), "text_for(%d) is non-empty" % step)
    expect(Coach.text_for(0) == "Tap a number that repeats in its row or column to shade it.", "text_for(0) is the shade prompt")
    expect(Coach.text_for(1) == "Tap a square again to mark one you will keep.", "text_for(1) is the keep prompt")
    expect(Coach.text_for(2) == "Finish the board: no repeats, no touching shades, one white path.", "text_for(2) is the finish prompt")
    for step in [-1, 3, 4]:
        expect(Coach.text_for(step) == "", "text_for(%d) is empty outside 0..2" % step)
