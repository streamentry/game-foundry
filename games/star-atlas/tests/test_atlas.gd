extends SceneTree
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Factory = preload("res://scripts/level_factory.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("atlas watchdog")
        quit(1))
    call_deferred("_run")

func _clean() -> void:
    DailyBoard.clear_all()
    Coach.clear()
    Milestones.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _run() -> void:
    _clean()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    root.size = Vector2i(390, 844)
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame

    # Three boards unlocked; board 10 recorded as solved although locked (milestone path).
    app.state["unlocked"] = 3
    Milestones.record("9", Factory.COUNT)
    app.atlas_button.pressed.emit()
    await process_frame
    await process_frame
    var atlas = app.atlas
    expect(atlas.visible, "the Atlas opens from its button")
    var boards: Array = atlas.board_buttons
    expect(boards.size() == Factory.COUNT, "the Atlas lists every board (%d)" % boards.size())
    var enabled: Array = []
    for i in range(boards.size()):
        if not boards[i].disabled:
            enabled.append(i)
    expect(enabled == [0, 1, 2], "only unlocked boards are enabled: %s" % str(enabled))
    expect(boards[0].accessibility_name == "Round 1, mapped", "round 1 is mapped")
    expect(boards[1].accessibility_name == "Round 2, mapped", "round 2 is mapped")
    expect(not boards[2].accessibility_name.contains("mapped"), "round 3 is not mapped yet")
    expect(boards[49].accessibility_name == "Round 50, locked", "a locked board says so")
    expect(boards[9].accessibility_name == "Round 10, locked", "a locked board reads as locked even when recorded")
    expect(boards[9].get_child_count() == 1, "a board recorded as solved in milestones draws its star")
    expect(boards[0].get_child_count() == 1 and boards[2].get_child_count() == 0, "only mapped boards draw a star")
    expect(boards[0].get_theme_stylebox("normal").border_width_left == 3, "current board has the 3 px accent border")
    expect(boards[1].get_theme_stylebox("normal").border_width_left == 0, "other boards have no current border")

    var small: Array = []
    for b in boards + [atlas.close_button]:
        var s: Vector2 = (b as Control).size
        if s.x < 44.0 or s.y < 44.0:
            small.append("%s %dx%d" % [str(b.get("text")), int(s.x), int(s.y)])
    expect(small.is_empty(), "every Atlas button is at least 44 px; small: %s" % ", ".join(small))

    # A locked board is ignored and the panel stays open.
    atlas.board_chosen.emit(50)
    await process_frame
    expect(app.state["level"] == 0, "a locked board does not load")
    expect(atlas.visible, "the panel stays open after a locked board is chosen")

    # An unlocked board loads, saves and hides the panel.
    boards[2].pressed.emit()
    await process_frame
    expect(app.state["level"] == 2, "choosing round 3 loads it")
    expect(not atlas.visible, "choosing a board hides the Atlas")
    expect(Progress.load_saved()["level"] == 2, "the chosen board is saved")
    expect(app.atlas_button.has_focus(), "focus returns to the Atlas button")

    # Reopen on board 3: it is the current board and gets focus.
    app.atlas_button.pressed.emit()
    await process_frame
    expect(boards[2].has_focus(), "reopening focuses the current board")

    # Close hides the panel and returns focus.
    atlas.close_button.pressed.emit()
    await process_frame
    expect(not atlas.visible, "Close hides the Atlas")
    expect(app.atlas_button.has_focus(), "Close returns focus to the Atlas button")

    # Daily board: the Atlas is unavailable and returns when the journey is back.
    app._toggle_daily()
    await process_frame
    expect(app.atlas_button.disabled, "the Atlas is disabled on today's board")
    app._toggle_daily()
    await process_frame
    expect(not app.atlas_button.disabled, "the Atlas is enabled again after returning")
    expect(app.state["level"] == 2, "returning from today's board keeps the journey board")

    app.queue_free()
    await process_frame
    _clean()
    print("ATLAS: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
