extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _check_fixtures()
    _check_random_boards()
    await _check_scene()
    print("Conflicts: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)

## Cells of a board's cage that carry values which break the cage's own clue.
func _wrong_fill(level: Dictionary, cage: Dictionary) -> Array:
    var ids: Array = cage["cells"]
    var total: int = 1
    for _i in range(ids.size()):
        total *= 4
    for code in range(total):
        var entries: Array = Rules.blank(level)
        var rest: int = code
        for id in ids:
            entries[int(id)] = rest % 4 + 1
            rest = int(rest / 4)
        if not Rules.cage_done(cage, entries):
            return entries
    return []

func _check_fixtures() -> void:
    var level: Dictionary = Factory.make(0)
    var blank: Array = Rules.blank(level)
    expect(Rules.problems(level, blank).is_empty(), "empty board has no problems")
    expect(Rules.problem_text(level, blank) == "", "empty board has no problem text")

    var row_pair: Array = Rules.blank(level)
    row_pair[0] = 3
    row_pair[2] = 3
    var row_found: Array = Rules.problems(level, row_pair).filter(func(p): return p["kind"] == "row")
    expect(row_found.size() == 1, "two equal digits in a row give one row problem")
    if row_found.size() == 1:
        expect(row_found[0]["cells"] == [0, 2], "row problem names exactly the two clashing cells")
        expect(row_found[0]["digit"] == 3 and row_found[0]["index"] == 0, "row problem names digit and row")
    expect(Rules.problem_text(level, row_pair) == "Two 3s in row 1.", "row clash sentence")
    expect(Rules.status(level, row_pair) == "Two 3s in row 1.", "status shows the row clash")

    var triple: Array = Rules.blank(Factory.make(0))
    triple[4] = 1
    triple[5] = 1
    triple[6] = 1
    expect(Rules.problem_text(Factory.make(0), triple) == "Repeated 1 in row 2.", "three copies say Repeated")

    var column_pair: Array = Rules.blank(level)
    column_pair[0] = 2
    column_pair[8] = 2
    var column_found: Array = Rules.problems(level, column_pair)
    expect(column_found.size() == 1 and column_found[0]["kind"] == "column", "two equal digits in a column give one column problem")
    if column_found.size() == 1:
        expect(column_found[0]["cells"] == [0, 8], "column problem names exactly the two clashing cells")
    expect(Rules.problem_text(level, column_pair) == "Two 2s in column 1.", "column clash sentence")

    for k in [0, Factory.COUNT - 1]:
        var board: Dictionary = Factory.make(k)
        var cage: Dictionary = board["cages"][0]
        var wrong: Array = _wrong_fill(board, cage)
        expect(not wrong.is_empty(), "a wrong fill exists for the first cage of level %d" % k)
        var cage_found: Array = Rules.problems(board, wrong).filter(func(p): return p["kind"] == "cage")
        expect(cage_found.size() == 1, "one wrong complete cage gives one cage problem (level %d)" % k)
        if cage_found.size() == 1:
            expect(cage_found[0]["index"] == 0, "cage problem points at its cage index")
            expect(cage_found[0]["cells"] == cage["cells"], "cage problem cells equal the cage cells")
            expect(cage_found[0]["label"] == "%d%s" % [int(cage["target"]), str(cage["op"])], "cage problem carries the clue label")
        var first: Dictionary = Rules.problems(board, wrong)[0]
        if first["kind"] == "cage":
            expect(Rules.problem_text(board, wrong) == "The %s cage cannot meet its clue with these numbers." % str(first["label"]), "cage clash sentence names the cage")

func _check_random_boards() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261130
    for n in range(2000):
        var index: int = rng.randi_range(0, Factory.COUNT - 1)
        var level: Dictionary = Factory.make(index)
        var entries: Array = Rules.blank(level)
        for i in range(16):
            entries[i] = 0 if rng.randf() < 0.5 else rng.randi_range(1, 4)
        var found: Array = Rules.problems(level, entries)
        var conflict: bool = Rules.has_conflict(level, entries)
        expect(found.is_empty() == (not conflict), "problems empty exactly when there is no conflict (board %d, sample %d)" % [index, n])
        for p in found:
            if p["kind"] == "row" or p["kind"] == "column":
                var digit: int = int(p["digit"])
                expect(p["cells"].size() >= 2, "line problem has at least two cells")
                for c in p["cells"]:
                    var cell: int = int(c)
                    var same_line: bool = int(cell / 4) == int(p["index"]) if p["kind"] == "row" else cell % 4 == int(p["index"])
                    expect(same_line, "line problem cells share the row or column")
                    expect(int(entries[cell]) == digit, "line problem cells hold the digit")
        if conflict:
            expect(Rules.problem_text(level, entries) != "", "conflict always has a sentence")
            expect(Rules.status(level, entries) == Rules.problem_text(level, entries), "status is the problem sentence on conflict")

func _check_scene() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for the clash check")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    # Pick a digit that is safe in cell 0 on its own, so only the pair clashes.
    var digit: int = 0
    for d in range(1, 5):
        var alone: Array = Rules.blank(app.level)
        alone[0] = d
        if Rules.problems(app.level, alone).is_empty():
            digit = d
            break
    expect(digit > 0, "some digit fits cell 0 alone")

    app._select(0)
    app._enter(digit)
    app._select(1)
    app._enter(digit)
    expect(app.feedback.text.contains("row 1"), "clash feedback names row 1")
    expect(app.cells[0].accessibility_name.contains("clashes"), "first clashing cell is announced as clashing")
    expect(app.cells[1].accessibility_name.contains("clashes"), "second clashing cell is announced as clashing")
    var normal: StyleBoxFlat = app.cells[1].get_theme_stylebox("normal")
    expect(normal.border_color == Color("#A31F1F"), "clashing cell border uses the error colour")
    expect(normal.border_width_top == 3 and normal.border_width_left == 3, "clashing cell border is 3 px")

    app._undo()
    var any_clash: bool = false
    for cell in app.cells:
        if cell.accessibility_name.contains("clashes"):
            any_clash = true
    expect(not any_clash, "after undo no cell is announced as clashing")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
