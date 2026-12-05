extends SceneTree
## Ripple reach: the squares in the selected square's row and column within distance k.
const DailyBoard = preload("res://scripts/daily_board.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _check_reach_cells()
    await _check_scene()
    print("Reach: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)

func _check_reach_cells() -> void:
    expect(Rules.reach_cells(0, 1) == [1, 4], "reach of corner digit 1")
    expect(Rules.reach_cells(5, 2) == [1, 4, 6, 7, 9, 13], "reach of inner cell digit 2")
    expect(Rules.reach_cells(15, 4) == [3, 7, 11, 12, 13, 14], "reach of far corner digit 4")
    for x in range(16):
        expect(Rules.reach_cells(x, 0) == [], "digit 0 reaches nothing at %d" % x)
        for k in range(1, 5):
            var reach: Array = Rules.reach_cells(x, k)
            expect(not reach.has(x), "reach of %d excludes itself at k=%d" % [x, k])
            for p in reach:
                var same_row: bool = int(p / 4) == int(x / 4)
                var same_col: bool = p % 4 == x % 4
                expect(same_row or same_col, "reach cell %d shares a line with %d" % [p, x])
                var dist: int = absi(p % 4 - x % 4) if same_row else absi(int(p / 4) - int(x / 4))
                expect(dist >= 1 and dist <= k, "reach cell %d within %d of %d" % [p, k, x])

func _check_scene() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads for reach check")
    if scene == null:
        return
    var app = scene.instantiate()
    root.add_child(app)
    app.motion.reduced_motion = true
    await process_frame
    var blank: Array = Rules.blank(app.level)
    var target: int = -1
    for i in range(blank.size()):
        if int(blank[i]) != 0:
            continue
        # Pick a square where a 1 is legal, so the keypad entry is accepted.
        if Progress.place(Rules.blank(app.level), app.level, i, 1):
            target = i
            break
    expect(target >= 0, "an editable square accepts a 1")
    if target < 0:
        app.queue_free()
        await process_frame
        return
    var reach: Array = Rules.reach_cells(target, 1)
    app._tap(target)
    app._enter(1)
    await process_frame
    expect(int(app.state["entries"][target]) == 1, "keypad records 1 on the target square")
    expect(app.info_label.text.contains("~"), "selected 1 shows the reach message with ~")
    for p in reach:
        expect(app.cells[p].text.ends_with("~"), "reach cell %d is marked with ~" % p)
        expect(app.cells[p].accessibility_name.contains("in reach"), "reach cell %d is announced as in reach" % p)
    var outside: int = -1
    for p in range(16):
        if p != target and not reach.has(p):
            outside = p
            break
    expect(outside >= 0, "a square outside the reach exists")
    if outside >= 0:
        expect(not app.cells[outside].text.contains("~"), "square %d outside the reach is not marked" % outside)
        expect(not app.cells[outside].accessibility_name.contains("in reach"), "square %d outside the reach is not announced" % outside)
    app._enter(0)
    await process_frame
    for p in range(16):
        expect(not app.cells[p].text.contains("~"), "no ~ after erasing, square %d" % p)
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
