extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Motion = preload("res://scripts/motion.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

## Taps the reference solution with real cell input; returns the last tapped cell id.
func _solve(app) -> int:
    var answer: Array = Factory.reference_solution(0)
    var last_cell: int = -1
    for i in range(answer.size()):
        if int(answer[i]) > 0:
            var tube: Array = app.level["tubes"][i]
            last_cell = int(tube[int(answer[i]) - 1])
            app._tap(last_cell)
    return last_cell

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    # 1. Stamp exists under the board and starts hidden on a fresh board.
    expect(app.stamp != null and app.stamp.get_parent() == app.board,
        "balanced stamp is a child of the board")
    expect(not app.stamp.visible, "stamp is hidden on a fresh board")

    # 2. Taps pass through the stamp to the cells.
    expect(app.stamp.mouse_filter == Control.MOUSE_FILTER_IGNORE,
        "stamp panel ignores mouse input")
    expect(app.stamp.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE,
        "stamp label ignores mouse input")

    # 3. Solving with real taps shows the stamp.
    var last_cell: int = _solve(app)
    expect(Rules.complete(app.level, app.state["entries"]), "board 1 solves with real taps")
    expect(app.stamp.visible, "stamp is visible once the rack is solved")
    var word: Label = app.stamp.get_child(0)
    expect(word.text == "BALANCED", "stamp reads BALANCED")
    expect(word.get_theme_font_size("font_size") >= 16, "stamp text is at least 16 px")

    # 4. Undo hides it; tapping the final cell again shows it.
    app._undo()
    expect(not app.stamp.visible, "stamp hides after undo")
    app._tap(last_cell)
    expect(app.stamp.visible, "stamp shows again after re-solving by tap")

    # 5. Restart hides it.
    app._restart()
    expect(not app.stamp.visible, "stamp hides after restart")

    # 6. Next and Previous land on blank or saved boards with a matching stamp.
    _solve(app)
    expect(app.stamp.visible, "stamp shows after second solve")
    app._next()
    await process_frame
    expect(app.state["level"] == 1, "next moves to board 2")
    expect(not app.stamp.visible, "stamp is hidden on blank board 2")
    app._previous()
    await process_frame
    expect(app.state["level"] == 0, "previous returns to board 1")
    expect(app.stamp.visible == Rules.complete(app.level, app.state["entries"]),
        "stamp matches solved state after previous navigation")

    # 7. Reduce motion: the stamp appears instantly with no tween.
    app.reduced_motion = true
    app.motion.reduced_motion = true
    app._restart()
    while Motion.running(app.stamp) > 0:
        await process_frame
    _solve(app)
    expect(app.stamp.visible, "stamp shows under reduce motion")
    expect(app.stamp.offset_transform_scale == Vector2.ONE,
        "stamp scale rests at one under reduce motion")
    expect(Motion.running(app.stamp) == 0, "no stamp tween runs under reduce motion")
    app.reduced_motion = false
    app.motion.reduced_motion = false

    # 8. The stamp's unrotated rect lies inside the board.
    var rect: Rect2 = app.stamp.get_rect()
    expect(rect.position.x >= 0.0 and rect.position.y >= 0.0
        and rect.end.x <= 341.0 and rect.end.y <= 341.0,
        "stamp rect lies inside the 341 px board")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Solve stamp: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
