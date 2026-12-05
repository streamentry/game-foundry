extends SceneTree
## Grass the finished lines: blanks in rows or columns that already hold their full
## tent count become grass. Pure checks use an independent expectation; scene checks
## cover the button, one undo step and the disabled state.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/tent_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


## Independent expectation: blank squares in a met row or column become 2, all else unchanged.
func _expected(level: Dictionary, marks: Array) -> Array:
    var n: int = int(level["size"])
    var tents: Array = Rules.tents_from_marks(marks)
    var rows: Array = []
    var cols: Array = []
    rows.resize(n)
    cols.resize(n)
    rows.fill(0)
    cols.fill(0)
    for t in tents:
        rows[int(int(t) / n)] += 1
        cols[int(t) % n] += 1
    var result: Array = marks.duplicate()
    for i in range(marks.size()):
        if int(marks[i]) != 0:
            continue
        var r: int = int(i / n)
        var c: int = i % n
        if rows[r] == int(level["rows"][r]) or cols[c] == int(level["cols"][c]):
            result[i] = 2
    return result


func _pure_checks(index: int) -> void:
    var level: Dictionary = Factory.make(index)
    var blank: Array = Rules.blank_marks(level)
    var before: Array = blank.duplicate()
    var once: Array = Rules.grass_for_met_lines(level, blank)
    expect(blank == before, "board %d: input is not mutated" % index)
    expect(once == _expected(level, blank), "board %d: blank board grass matches expectation" % index)
    expect(Rules.grass_for_met_lines(level, once) == once,
        "board %d: grassing twice changes nothing more" % index)
    for i in range(blank.size()):
        if level["trees"].has(i):
            expect(once[i] == -1, "board %d: tree %d stays a tree" % [index, i])


## Places the reference tents of one row and checks the row's blanks, not others.
func _row_met_check(index: int) -> void:
    var level: Dictionary = Factory.make(index)
    var n: int = int(level["size"])
    var answer: Array = Factory.reference_tents(index)
    var marks: Array = Rules.blank_marks(level)
    var row_tents: Array = []
    for t in answer:
        if int(int(t) / n) == 0:
            row_tents.append(int(t))
    for t in row_tents:
        marks[t] = 1
    var grassed: Array = Rules.grass_for_met_lines(level, marks)
    expect(grassed == _expected(level, marks), "board %d: partial solution matches expectation" % index)
    var target: int = int(level["rows"][0])
    expect(row_tents.size() == target, "board %d: reference row 0 meets its target" % index)
    for c in range(n):
        if not level["trees"].has(c):
            expect(grassed[c] == (2 if marks[c] == 0 else marks[c]),
                "board %d: met row 0 column %d grassed when blank" % [index, c])


## Row 0 holds target + 1 tents, so it is over its count and must not be grassed.
func _over_full_check() -> void:
    var level: Dictionary = Factory.make(0)
    var n: int = int(level["size"])
    var target: int = int(level["rows"][0])
    var marks: Array = Rules.blank_marks(level)
    var placed: int = 0
    for c in range(n):
        if placed == target + 1:
            break
        if not level["trees"].has(c):
            marks[c] = 1
            placed += 1
    expect(placed == target + 1, "row 0 has room for one tent over its target")
    var grassed: Array = Rules.grass_for_met_lines(level, marks)
    expect(grassed == _expected(level, marks), "over-full row matches expectation")
    for c in range(n):
        if marks[c] != 0:
            continue
        # Row 0 tents sit in other columns, so a blank square's column holds 0 tents.
        var col_met: bool = int(level["cols"][c]) == 0
        if not col_met:
            expect(grassed[c] == 0, "over-full row 0 does not grass column %d" % c)


func _invalid_checks() -> void:
    var level: Dictionary = Factory.make(0)
    var short: Array = Rules.blank_marks(level)
    short.resize(3)
    expect(Rules.grass_for_met_lines(level, short) == short, "short marks are returned unchanged")
    var bad: Array = Rules.blank_marks(level)
    var tree: int = int(level["trees"][0])
    bad[tree] = 1
    expect(Rules.grass_for_met_lines(level, bad) == bad, "tent on a tree is returned unchanged")


func _scene_checks() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports for grass checks")
    if scene == null:
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame

    var level: Dictionary = app.level
    var n: int = int(level["size"])
    var fresh: Array = app.state["marks"].duplicate()
    var fresh_changes: bool = Rules.grass_for_met_lines(level, fresh) != fresh
    expect(app.grass_button.disabled == (not fresh_changes),
        "grass button state matches whether a fresh board would change")

    var answer: Array = Factory.reference_tents(0)
    for t in answer:
        if int(int(t) / n) == 0:
            app._set_mark(int(t), 1)
    expect(not app.grass_button.disabled, "grass button enabled once row 0 is met")
    var before: Array = app.state["marks"].duplicate()
    var history_before: int = app.history.size()
    app._grass_lines()
    expect(app.state["marks"] != before, "grass changes the marks")
    expect(app.history.size() == history_before + 1, "grass adds exactly one history entry")
    var expected: Array = Rules.grass_for_met_lines(level, before)
    expect(app.state["marks"] == expected, "scene grass matches the pure function")
    expect(app.grass_button.disabled, "grass button disabled when nothing more would change")
    app._grass_lines()
    expect(app.history.size() == history_before + 1, "pressing again adds no history entry")
    app._undo()
    expect(app.state["marks"] == before, "undo restores the exact marks before grass")
    expect(not app.grass_button.disabled, "undo re-enables grass when it would change marks")

    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    for index in [0, 50, 100]:
        _pure_checks(index)
        _row_met_check(index)
    _over_full_check()
    _invalid_checks()
    await _scene_checks()
    print("test_grass_lines: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
