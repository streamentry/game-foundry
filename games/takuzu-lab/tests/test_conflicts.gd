extends SceneTree
## Named conflicts: pure cases, a seeded agreement check against binary_rules.gd, and the live scene.

const Conflicts = preload("res://scripts/conflicts.gd")
const Rules = preload("res://scripts/binary_rules.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _expect_conflict(board: Array, kind: String, cells: Array, label: String) -> void:
    var found: Dictionary = Conflicts.find(board)
    _expect(str(found.get("kind", "")) == kind, "%s: kind is %s, got %s" % [label, kind, str(found.get("kind", ""))])
    _expect(found.get("cells", []) == cells, "%s: cells are %s" % [label, str(cells)])
    _expect(str(found.get("text", "")).begins_with("Contradiction: "), "%s: text starts with Contradiction" % label)


func _check_pure() -> void:
    var partial: Array = [
        [0, 0, 1, -1],
        [0, -1, -1, -1],
        [-1, -1, 1, -1],
        [-1, -1, -1, -1]
    ]
    _expect(Conflicts.find(partial).is_empty(), "valid partial board has no conflict")

    var row_triple: Array = [
        [-1, -1, -1, -1],
        [0, 0, 0, -1],
        [-1, -1, -1, -1],
        [-1, -1, -1, -1]
    ]
    var found: Dictionary = Conflicts.find(row_triple)
    _expect_conflict(row_triple, "triple", [4, 5, 6], "row triple")
    _expect(str(found.get("text", "")).contains("Row 2"), "row triple names Row 2")

    var column_triple: Array = [
        [-1, 1, -1, -1],
        [-1, 1, -1, -1],
        [-1, 1, -1, -1],
        [-1, -1, -1, -1]
    ]
    found = Conflicts.find(column_triple)
    _expect_conflict(column_triple, "triple", [1, 5, 9], "column triple")
    _expect(str(found.get("text", "")).contains("Column 2"), "column triple names Column 2")

    var row_balance: Array = [
        [0, 0, 1, 0],
        [-1, -1, -1, -1],
        [-1, -1, -1, -1],
        [-1, -1, -1, -1]
    ]
    found = Conflicts.find(row_balance)
    _expect_conflict(row_balance, "balance", [0, 1, 3], "row balance")
    _expect(str(found.get("text", "")).contains("Row 1"), "row balance names Row 1")
    _expect(str(found.get("text", "")).contains("two"), "row balance on 4x4 says two")

    var twin_rows: Array = [
        [0, 0, 1, 1],
        [0, 0, 1, 1],
        [1, 1, 0, 0],
        [1, 1, 0, 0]
    ]
    found = Conflicts.find(twin_rows)
    _expect_conflict(twin_rows, "twin", [0, 1, 2, 3, 4, 5, 6, 7], "identical rows")
    _expect(str(found.get("text", "")).contains("Row 1 and Row 2"), "identical rows name both rows")

    var twin_columns: Array = [
        [0, 0, 1, -1],
        [1, 1, 0, -1],
        [0, 0, 1, -1],
        [1, 1, 0, -1]
    ]
    found = Conflicts.find(twin_columns)
    _expect_conflict(twin_columns, "twin", [0, 1, 4, 5, 8, 9, 12, 13], "identical columns")
    _expect(str(found.get("text", "")).contains("Column 1 and Column 2"), "identical columns name both columns")

    _expect(Conflicts.find([[0, 1], [0]]).is_empty(), "ragged board yields no conflict")
    _expect(Conflicts.find([[0, 3, -1, -1], [-1, -1, -1, -1], [-1, -1, -1, -1], [-1, -1, -1, -1]]).is_empty(), "out-of-range value yields no conflict")


func _check_fuzz() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261210
    for i in range(3000):
        var n: int = 4 if rng.randi() % 2 == 0 else 6
        var board: Array = []
        for r in range(n):
            var row: Array = []
            for c in range(n):
                row.append(rng.randi_range(-1, 1))
            board.append(row)
        _expect(Conflicts.find(board).is_empty() == Rules.is_valid(board), "fuzz board %d: conflict emptiness matches is_valid" % i)


func _check_scene() -> void:
    var path: String = "user://takuzu_progress_v1.json"
    DailyBoard.clear_all()
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

    var scene: PackedScene = load("res://scenes/main.tscn")
    _expect(scene != null, "main scene loads for conflict check")
    if scene == null:
        return
    var app: Control = scene.instantiate()
    root.add_child(app)
    await process_frame

    app._open_level(1)
    await process_frame
    app.board[0] = [0, 0, 0, 1]
    app._refresh()
    _expect(app.conflict_cells.size() > 0, "forced triple sets conflict cells")
    _expect(app.status_label.text.begins_with("Contradiction: "), "status line shows the named contradiction")
    _expect(app.status_label.text.contains("Row 1"), "status line names Row 1")
    var ring: StyleBoxFlat = app.cell_buttons[0].get_theme_stylebox("normal") as StyleBoxFlat
    _expect(ring != null and ring.border_width_left == 3, "conflicting square draws a 3 px ring")
    var free_col: int = -1
    for c in range(4):
        if app.puzzle["givens"][0][c] == -1 and app.conflict_cells.has(c):
            free_col = c
            break
    if free_col != -1:
        var focus_ring: StyleBoxFlat = app.cell_buttons[free_col].get_theme_stylebox("focus") as StyleBoxFlat
        _expect(focus_ring != null and focus_ring.expand_margin_left == 3.0, "focus ring sits outside a conflicting square")

    app.board = app.puzzle["givens"].duplicate(true)
    app._refresh()
    _expect(app.conflict_cells.is_empty(), "restored board clears conflict cells")
    if free_col != -1:
        var calm_ring: StyleBoxFlat = app.cell_buttons[free_col].get_theme_stylebox("focus") as StyleBoxFlat
        _expect(calm_ring != null and calm_ring.expand_margin_left == 0.0, "focus ring returns inside once the conflict clears")
    var plain: StyleBoxFlat = app.cell_buttons[0].get_theme_stylebox("normal") as StyleBoxFlat
    _expect(plain != null and plain.border_width_left == 1, "restored square returns to normal border")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    HintLog.clear_all()


func _run() -> void:
    _check_pure()
    _check_fuzz()
    await _check_scene()
    print("conflicts checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
