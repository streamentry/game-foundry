extends SceneTree
## conflict_cells marks only the tents that break a local rule, and status() names
## the first touching pair by row and column. The scene part checks that the marks
## reach the squares and that Undo clears them.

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


## True when the tents stay within the row and column counts of the board.
func _fits(board: Dictionary, tents: Array) -> bool:
    var counts: Dictionary = Rules.line_counts(board, tents)
    return _under(counts["rows"], board["rows"]) and _under(counts["cols"], board["cols"])


func _under(have: Array, target: Array) -> bool:
    for i in range(have.size()):
        if int(have[i]) > int(target[i]):
            return false
    return true


## Two non-tree squares that touch (even diagonally) and fit the line counts.
func _touching_pair(board: Dictionary) -> Array:
    var total: int = int(board["size"]) * int(board["size"])
    for a in range(total):
        for b in range(a + 1, total):
            if board["trees"].has(a) or board["trees"].has(b):
                continue
            if Rules.touching(board, a, b) and _fits(board, [a, b]):
                return [a, b]
    return []


## k + 1 non-tree squares in one row, where k is that row's target count.
func _over_row(board: Dictionary) -> Array:
    var n: int = int(board["size"])
    for r in range(n):
        var free: Array = []
        for c in range(n):
            if not board["trees"].has(r * n + c):
                free.append(r * n + c)
        if free.size() > int(board["rows"][r]):
            return free.slice(0, int(board["rows"][r]) + 1)
    return []


func _marks_for(board: Dictionary, tents: Array) -> Array:
    var marks: Array = Rules.blank_marks(board)
    for id in tents:
        marks[int(id)] = 1
    return marks


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var board: Dictionary = Factory.make(0)
    var n: int = int(board["size"])
    var blank: Array = Rules.blank_marks(board)
    expect(Rules.conflict_cells(board, blank).is_empty(), "blank board has no conflicts")

    var answer: Array = Factory.reference_tents(0)
    expect(Rules.conflict_cells(board, _marks_for(board, answer)).is_empty(),
        "solved board has no conflicts")
    expect(Rules.conflict_cells(board, _marks_for(board, [answer[0]])).is_empty(),
        "one correct tent on a partial board has no conflicts")

    var invalid: Array = Rules.blank_marks(board)
    invalid.resize(3)
    expect(Rules.conflict_cells(board, invalid).is_empty(), "invalid marks give no conflicts")

    var pair: Array = _touching_pair(board)
    expect(pair.size() == 2, "board 0 has a diagonal or orthogonal touching pair that fits the counts")
    if pair.size() == 2:
        var a: int = int(pair[0])
        var b: int = int(pair[1])
        expect(Rules.touching(board, a, b), "chosen pair touches")
        var marks: Array = _marks_for(board, [a, b])
        expect(Rules.conflict_cells(board, marks) == [a, b],
            "two touching tents are both flagged, sorted")
        var text: String = Rules.status(board, marks)
        expect(text.contains("row"), "touch status names rows")
        expect(text.contains("row %d, column %d" % [int(a / n) + 1, a % n + 1]),
            "touch status names the first tent's square")
        expect(text.contains("row %d, column %d" % [int(b / n) + 1, b % n + 1]),
            "touch status names the second tent's square")

    var over: Array = _over_row(board)
    expect(not over.is_empty(), "found a row with one more free square than its count")
    if not over.is_empty():
        var flagged: Array = Rules.conflict_cells(board, _marks_for(board, over))
        for id in over:
            expect(flagged.has(int(id)), "tent %d in an over-full row is flagged" % int(id))
        expect(_is_sorted(flagged), "row conflicts are sorted")

    for i in range(Factory.COUNT):
        var other: Dictionary = Factory.make(i)
        var solved: Array = Factory.reference_tents(i)
        expect(Rules.conflict_cells(other, _marks_for(other, solved)).is_empty(),
            "board %d reference solution has no conflicts" % i)

    _run_scene()


func _is_sorted(values: Array) -> bool:
    var copy: Array = values.duplicate()
    copy.sort()
    return copy == values


func _run_scene() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    var pair: Array = _touching_pair(Factory.make(0))
    if pair.size() == 2:
        var a: int = int(pair[0])
        var b: int = int(pair[1])
        app._tap(a)
        app._tap(b)
        expect(app.cells[a].conflict, "scene flags the first touching tent")
        expect(app.cells[b].conflict, "scene flags the second touching tent")
        expect(app.cells[a].accessibility_name.contains("breaks a rule"),
            "scene announces the conflict to assistive tech")
        app._undo()
        expect(not app.cells[a].conflict, "undo clears the conflict on the first tent")
        expect(not app.cells[b].conflict, "undo leaves the second square clear")
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("test_conflict_cells: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
