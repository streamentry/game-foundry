extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene: an open
## daily board comes back with the same cells after a restart, leaving it for a level
## is remembered, coming back resumes the same cells, and a saved board for another day
## is ignored. Cells are changed through the game's own move function.
const Factory = preload("res://scripts/puzzle_factory.gd")
const Store = preload("res://scripts/progress_store.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("daily resume watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


## Changes the first two editable cells through the game's move function.
func _mark_two_cells(app: Node) -> void:
    var marked: int = 0
    var size: int = int(app.puzzle["size"])
    for r in range(size):
        for c in range(size):
            if marked < 2 and app.puzzle["givens"][r][c] == -1:
                var value: int = 0 if int(app.board[r][c]) != 0 else 1
                app._apply_move(r, c, value)
                marked += 1


func _run() -> void:
    _clean()
    var today: String = Daily.today()
    var scene: Node = await _open_scene()
    expect(scene.mode == "daily" and scene.day == today, "first launch opens today's board")
    var milestones_before: int = Milestones.solved_count()

    _mark_two_cells(scene)
    var marks_before: Array = scene.board.duplicate(true)
    expect(marks_before != scene.puzzle["givens"], "two cells were changed on today's board")
    expect(DailyBoard.was_open(today), "the open daily board is saved")
    scene.queue_free()
    await process_frame

    # Restart with today's board open: the same cells come back.
    scene = await _open_scene()
    expect(scene.mode == "daily" and scene.day == today, "restart opens today's board")
    expect(scene.board == marks_before, "restart keeps the same cells")
    expect(scene.daily_label.text == Daily.status_text(today), "restart shows the daily status")

    # Leave for a journey level: closed state is remembered.
    scene._open_level(1)
    expect(scene.mode == "level", "leaving today's board opens the level")
    expect(not DailyBoard.was_open(today), "leaving today's board records it as closed")
    expect(Milestones.solved_count() == milestones_before, "leaving today's board changes no badges")
    scene.queue_free()
    await process_frame

    scene = await _open_scene()
    expect(scene.mode == "level", "restart after leaving opens the level")

    # Back to today's board: the same cells come back.
    scene._open_daily()
    expect(scene.mode == "daily" and scene.board == marks_before, "today's board resumes the same cells")
    scene.queue_free()
    await process_frame

    # A saved board for another day is ignored.
    _clean()
    var other_day: String = "2000-01-01"
    var other_puzzle: Dictionary = Factory.for_day(other_day, 4)
    var other_board: Array = other_puzzle["givens"].duplicate(true)
    for r in range(int(other_puzzle["size"])):
        for c in range(int(other_puzzle["size"])):
            if other_board[r][c] == -1:
                other_board[r][c] = 0
                break
        if other_board != other_puzzle["givens"]:
            break
    DailyBoard.save(other_day, true, {"version": Store.SAVE_VERSION, "mode": "daily",
        "day": other_day, "level": 0, "size": other_puzzle["size"],
        "seed": other_puzzle["seed"], "board": other_board})
    expect(not DailyBoard.was_open(today), "another day's open board is not open today")
    scene = await _open_scene()
    expect(scene.day == today, "another day's board does not open on start")
    scene._open_daily()
    expect(scene.board == scene.puzzle["givens"], "another day's cells are ignored")
    expect(scene.board != other_board, "another day's cells do not reach today's board")
    scene.queue_free()
    await process_frame

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
