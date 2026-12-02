extends SceneTree
## Settled-line ticks. Rules.settled_lines must match its written rule on hand-made
## fixtures and a brute-force walk on the real boards (blank, random and reference
## entries). On the reference solution every line is settled. On the real scene one
## tick per row and per column shows a check exactly where the pure result says so,
## after taps, undo and restart, and on 6x6 and 7x7 boards. Grid plus ticks fit 360 px.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const REFERENCE_BOARDS := [0, 30, 60, 83]
const CHECK := "✓"

var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _clean() -> void:
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

## Independent of Rules.settled_lines: a line is settled when its unshaded numbers
## are all different, found by collecting them and checking with Array.has.
func _brute(level: Dictionary, entries: Array) -> Dictionary:
    var n: int = int(level["size"])
    var rows: Array = []
    var cols: Array = []
    for line in range(n):
        var row_values: Array = []
        var col_values: Array = []
        var row_ok := true
        var col_ok := true
        for k in range(n):
            var r: int = line * n + k
            var c: int = k * n + line
            if int(entries[r]) != 1:
                if row_values.has(int(level["numbers"][r])):
                    row_ok = false
                row_values.append(int(level["numbers"][r]))
            if int(entries[c]) != 1:
                if col_values.has(int(level["numbers"][c])):
                    col_ok = false
                col_values.append(int(level["numbers"][c]))
        rows.append(row_ok)
        cols.append(col_ok)
    return {"rows": rows, "cols": cols}

func _fixture_level() -> Dictionary:
    # Row 1: 1 2 3 4 | Row 2: 2 2 1 3 | Row 3: 4 1 2 3 | Row 4: 3 4 4 1
    return {"name": "Fixture", "size": 4,
        "numbers": [1, 2, 3, 4, 2, 2, 1, 3, 4, 1, 2, 3, 3, 4, 4, 1]}

func _with_shades(count_cells: int, shaded: Array, kept: Array = []) -> Array:
    var out: Array = []
    out.resize(count_cells)
    out.fill(0)
    for i in shaded:
        out[int(i)] = 1
    for i in kept:
        out[int(i)] = 2
    return out

func _pure_fixtures() -> void:
    var level: Dictionary = _fixture_level()
    var blank: Array = _with_shades(16, [])
    var lines: Dictionary = Rules.settled_lines(level, blank)
    # Blank: rows 1 and 3 repeat a 4 or a 2; columns 2 and 4 repeat a 2, 3 or 4.
    expect(lines["rows"] == [true, false, true, false], "blank fixture: rows settle where no number repeats")
    expect(lines["cols"] == [true, false, true, false], "blank fixture: columns settle where no number repeats")

    # Shading one of the two 2s in row 2 clears its repeat.
    var shaded: Array = _with_shades(16, [4])
    lines = Rules.settled_lines(level, shaded)
    expect(lines["rows"] == [true, true, true, false], "shading a repeated 2 settles its row")
    expect(lines["cols"] == [true, false, true, false], "shading a repeated 2 leaves its column with the other 2 unshaded")

    # A keep mark counts as unshaded: the marked 2 still repeats the plain 2.
    var kept: Array = _with_shades(16, [], [5])
    lines = Rules.settled_lines(level, kept)
    expect(lines["rows"] == [true, false, true, false], "a keep mark counts as unshaded and still repeats")

    # Shading the 2s in row 1 and row 2 (indices 1 and 5) settles row 2 and column 2.
    var two_shades: Array = _with_shades(16, [1, 5])
    lines = Rules.settled_lines(level, two_shades)
    expect(lines["rows"] == [true, true, true, false], "shading both 2s of column 2 settles row 2")
    expect(lines["cols"] == [true, true, true, false], "shading both 2s settles column 2")

    # Invalid input gives empty arrays.
    var short: Array = _with_shades(15, [])
    expect(Rules.settled_lines(level, short) == {"rows": [], "cols": []}, "wrong entry count gives empty arrays")
    var bad: Array = _with_shades(16, [])
    bad[3] = 3
    expect(Rules.settled_lines(level, bad) == {"rows": [], "cols": []}, "an entry above 2 gives empty arrays")
    expect(Rules.settled_lines({"size": 3, "numbers": [1, 1, 1, 1, 1, 1, 1, 1, 1]}, _with_shades(9, [])) == {"rows": [], "cols": []},
        "a level below the minimum size gives empty arrays")

func _random_entries(rng: RandomNumberGenerator, total: int) -> Array:
    var out: Array = []
    for i in range(total):
        out.append(rng.randi_range(0, 2))
    return out

func _board_checks() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261202
    for board in REFERENCE_BOARDS:
        var level: Dictionary = Factory.make(board)
        var total: int = int(level["size"]) * int(level["size"])
        var solution: Array = _with_shades(total, Factory.reference_shades(board))
        expect(Rules.complete(level, solution), "reference shades solve board %d" % (board + 1))
        var lines: Dictionary = Rules.settled_lines(level, solution)
        var all_true := true
        for flag in lines["rows"] + lines["cols"]:
            all_true = all_true and bool(flag)
        expect(lines["rows"].size() == int(level["size"]) and all_true,
            "every line is settled on the reference solution of board %d" % (board + 1))
        expect(lines == _brute(level, solution), "reference result matches brute force on board %d" % (board + 1))

        var blank: Array = _with_shades(total, [])
        expect(Rules.settled_lines(level, blank) == _brute(level, blank),
            "blank entries match brute force on board %d" % (board + 1))
        for trial in range(40):
            var entries: Array = _random_entries(rng, total)
            expect(Rules.settled_lines(level, entries) == _brute(level, entries),
                "random entries match brute force on board %d trial %d" % [board + 1, trial])

## True when every tick shows a check exactly where the pure result says so, and only
## settled ticks carry a spoken name.
func _ticks_match(app: Node) -> bool:
    var lines: Dictionary = Rules.settled_lines(app.level, app.state["entries"])
    var side: int = int(app.level["size"])
    if app.row_ticks.size() != side or app.col_ticks.size() != side:
        return false
    for i in range(side):
        var row_tick: Label = app.row_ticks[i]
        var col_tick: Label = app.col_ticks[i]
        var row_on: bool = bool(lines["rows"][i])
        var col_on: bool = bool(lines["cols"][i])
        if (row_tick.text == CHECK) != row_on or (col_tick.text == CHECK) != col_on:
            return false
        if (row_tick.text == "") != (row_tick.accessibility_name == ""):
            return false
        if (col_tick.text == "") != (col_tick.accessibility_name == ""):
            return false
    return true

func _scene_checks(app: Node) -> void:
    expect(app.row_ticks.size() == 4 and app.col_ticks.size() == 4, "4x4 board has four row ticks and four column ticks")
    expect(_ticks_match(app), "blank board ticks match the pure result")
    var caption: Label = app.caption_label
    expect(caption.text == tr("✓ marks a row or column with no repeated unshaded number."), "caption explains the check")
    expect(caption.get_theme_font_size("font_size") >= 16, "caption is at least 16 px")
    for tick in app.row_ticks + app.col_ticks:
        expect((tick as Label).get_theme_font_size("font_size") >= 16, "tick labels are at least 16 px")

    var solution: Array = Factory.reference_shades(0)
    for k in range(3):
        app._tap(int(solution[k]))
    expect(_ticks_match(app), "ticks match the pure result after three shades")
    app._tap(int(solution[0]))
    expect(_ticks_match(app), "ticks match the pure result after a keep mark")
    app._undo()
    expect(_ticks_match(app), "ticks match the pure result after undo")
    app._restart()
    expect(_ticks_match(app), "ticks match the pure result after restart")

    for id in solution:
        app._tap(int(id))
    expect(Rules.complete(app.level, app.state["entries"]), "reference shades solve board 0 on the scene")
    expect(_ticks_match(app), "ticks match the pure result on a solved board")
    expect(app.row_ticks.all(func(t: Label) -> bool: return t.text == CHECK), "every row shows a check when solved")
    app._undo()
    expect(_ticks_match(app), "ticks match the pure result after undoing the solve")

    # Larger boards rebuild their ticks: one per row and column, matching the pure result.
    for board in [30, 60]:
        Progress.set_level(app.state, board)
        app._load_level()
        await process_frame
        var side: int = int(app.level["size"])
        expect(app.row_ticks.size() == side and app.col_ticks.size() == side,
            "board %d has %d row and %d column ticks" % [board + 1, side, side])
        expect(_ticks_match(app), "board %d ticks match the pure result when loaded" % (board + 1))
        var shades: Array = Factory.reference_shades(board)
        for id in shades.slice(0, shades.size() / 2):
            app._tap(int(id))
        expect(_ticks_match(app), "board %d ticks match the pure result after taps" % (board + 1))
    Progress.set_level(app.state, 0)
    app._load_level()
    await process_frame

func _width_checks(app: Node) -> void:
    for side in range(Rules.MIN_SIDE, Rules.MAX_SIDE + 1):
        var cell: float = app._cell_side(side)
        expect(cell >= 44.0 and cell <= 77.0, "cell side for %dx%d stays within 44 to 77 px" % [side, side])
        var total: float = side * cell + (side - 1) * 4.0 + 4.0 + 20.0
        expect(total <= 360.0, "%dx%d grid with row ticks fits 360 px (%d)" % [side, side, int(total)])

    # The real minimum widths agree with the formula on a 7x7 board.
    Progress.set_level(app.state, 60)
    app._load_level()
    await process_frame
    var real: float = app.grid.get_combined_minimum_size().x + 4.0 + app.right_ticks.get_combined_minimum_size().x
    expect(real <= 360.0, "7x7 board area (grid + row ticks) is %d px, within 360" % int(real))
    Progress.set_level(app.state, 0)
    app._load_level()
    await process_frame

func _run() -> void:
    _clean()
    _pure_fixtures()
    _board_checks()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    await _scene_checks(app)
    await _width_checks(app)
    app.queue_free()
    await process_frame
    _clean()
    print("SETTLED: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
