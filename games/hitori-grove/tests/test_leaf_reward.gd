extends SceneTree
## The solved-board leaf (idea 5) on the real scene. Shaded squares show a drawn leaf in
## place of their "×" only when the whole board is solved. Leaves appear at once (no
## tween), disappear again on undo, and are hidden by a restart. Checked on board 0 (4x4)
## and board 60 (7x7).
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Rules = preload("res://scripts/rules.gd")
const LeafMark = preload("res://scripts/leaf_mark.gd")
const SETTINGS_FILE: String = "user://settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("leaf reward watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    if FileAccess.file_exists(SETTINGS_FILE):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))


func _visible_leaves(app: Node) -> int:
    var count := 0
    for leaf in app.leaf_marks:
        if (leaf as Control).visible:
            count += 1
    return count


## Leaves are visible exactly on the shaded squares, and every shaded square has its number.
func _leaves_match_shades(app: Node) -> bool:
    for index in range(app.cells.size()):
        var shaded: bool = int(app.state["entries"][index]) == 1
        if (app.leaf_marks[index] as Control).visible != shaded:
            return false
    return true


func _check_solve(app: Node, board: int) -> void:
    var solution: Array = Factory.reference_shades(board)
    var last: int = int(solution[solution.size() - 1])
    app._restart()
    for k in range(solution.size() - 1):
        app._set_entry(int(solution[k]), 1)

    expect(_visible_leaves(app) == 0, "board %d: no leaf before the board is solved" % (board + 1))
    expect(not Rules.complete(app.level, app.state["entries"]), "board %d: one shade short is not solved" % (board + 1))
    for k in range(solution.size() - 1):
        var cell: Button = app.cells[int(solution[k])]
        expect(cell.text.contains("×"), "board %d: unsolved shaded square keeps its ×" % (board + 1))

    app._set_entry(last, 1)
    expect(Rules.complete(app.level, app.state["entries"]), "board %d: the final shade solves it" % (board + 1))
    expect(_visible_leaves(app) == solution.size(), "board %d: one leaf per shaded square (%d of %d)" % [
        board + 1, _visible_leaves(app), solution.size()])
    expect(_leaves_match_shades(app), "board %d: leaves sit exactly on the shaded squares" % (board + 1))
    for index in range(app.cells.size()):
        var cell: Button = app.cells[index]
        var number: String = str(int(app.level["numbers"][index]))
        if int(app.state["entries"][index]) == 1:
            expect(not cell.text.contains("×"), "board %d: solved shaded square drops the ×" % (board + 1))
            expect(cell.text.contains(number), "board %d: solved shaded square keeps its number" % (board + 1))
            expect(cell.accessibility_name.contains("shaded"), "board %d: shaded square keeps its accessible name" % (board + 1))

    app._undo()
    expect(_visible_leaves(app) == 0, "board %d: undoing the winning move hides every leaf" % (board + 1))
    for k in range(solution.size() - 1):
        expect(app.cells[int(solution[k])].text.contains("×"), "board %d: undo brings the × back on shaded squares" % (board + 1))

    app._set_entry(last, 1)
    expect(_visible_leaves(app) == solution.size(), "board %d: re-solving shows the leaves again" % (board + 1))

    app._restart()
    expect(_visible_leaves(app) == 0, "board %d: restart hides every leaf" % (board + 1))


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    for leaf in scene.leaf_marks:
        expect((leaf as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "every LeafMark ignores the mouse")
    expect(scene.leaf_marks.size() == scene.cells.size(), "one LeafMark per cell")
    expect(_visible_leaves(scene) == 0, "no leaf on the first screen")

    Progress.set_level(scene.state, 0)
    scene._load_level()
    expect(int(scene.level["size"]) == 4, "board 0 is 4x4")
    _check_solve(scene, 0)

    Progress.set_level(scene.state, 60)
    scene._load_level()
    expect(int(scene.level["size"]) == 7, "board 60 is 7x7")
    expect(scene.leaf_marks.size() == scene.cells.size(), "7x7 board has one LeafMark per cell")
    _check_solve(scene, 60)

    scene.queue_free()
    await process_frame
    _clean()
    print("Hitori Grove leaf reward: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
