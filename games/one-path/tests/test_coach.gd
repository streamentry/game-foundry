extends SceneTree
## First-board coach: persistence, step rules, and the real first-board scene flow.

const Coach = preload("res://scripts/coach.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks := 0
var failures := 0

func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)

func _initialize() -> void:
    call_deferred("_run")

func _clear_files() -> void:
    for path in [Coach.PATH, Progress.FILE_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _write_raw(text: String) -> void:
    var file := FileAccess.open(Coach.PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _state(step: int, dismissed: bool) -> Dictionary:
    return {"step": step, "dismissed": dismissed}

func _check_persistence() -> void:
    _clear_files()
    var defaults := _state(0, false)
    expect(Coach.load_state() == defaults, "missing file loads defaults")

    _write_raw("{not json")
    expect(Coach.load_state() == defaults, "corrupt JSON loads defaults")

    _write_raw("{\"step\": 7, \"dismissed\": false}")
    expect(Coach.load_state() == defaults, "step above range loads defaults")

    _write_raw("{\"step\": -1, \"dismissed\": false}")
    expect(Coach.load_state() == defaults, "negative step loads defaults")

    _write_raw("{\"step\": 1.5, \"dismissed\": false}")
    expect(Coach.load_state() == defaults, "fractional step loads defaults")

    Coach.save_state(_state(2, true))
    expect(Coach.load_state() == _state(2, true), "save and load round trip")

    Coach.save_state(_state(3, false))
    expect(Coach.load_state() == _state(3, false), "done step round trips")

func _check_advance() -> void:
    var start := _state(0, false)
    var after_dot: Dictionary = Coach.advance(start, "first_dot")
    expect(after_dot["step"] == 1, "first_dot moves 0 to 1")
    expect(start["step"] == 0, "advance leaves the input unchanged")
    expect(after_dot != start, "advance returns a new dictionary")

    var after_line: Dictionary = Coach.advance(after_dot, "first_line")
    expect(after_line["step"] == 2, "first_line moves 1 to 2")
    expect(after_dot["step"] == 1, "second advance leaves its input unchanged")

    expect(Coach.advance(after_line, "first_dot")["step"] == 2, "first_dot never moves backwards")
    expect(Coach.advance(after_line, "first_line")["step"] == 2, "repeat first_line stays put")
    expect(Coach.advance(start, "first_line")["step"] == 2, "first_line alone can reach step 2")
    expect(Coach.advance(after_line, "solved")["step"] == 3, "solved finishes the coach")
    expect(Coach.advance(start, "solved")["step"] == 3, "solved from step 0 finishes the coach")
    expect(Coach.advance(start, "unknown_event") == start, "unknown event changes nothing")
    expect(Coach.advance(_state(2, true), "first_dot")["dismissed"], "advance keeps dismissed")

func _check_dismiss_and_visibility() -> void:
    var start := _state(1, false)
    var dismissed: Dictionary = Coach.dismiss(start)
    expect(dismissed["dismissed"] == true, "dismiss sets dismissed")
    expect(dismissed["step"] == 1, "dismiss keeps the step")
    expect(start["dismissed"] == false, "dismiss leaves the input unchanged")

    expect(Coach.should_show(_state(0, false), 0, 1, false), "fresh first board shows the coach")
    expect(not Coach.should_show(_state(0, false), 1, 1, false), "level 1 hides the coach")
    expect(not Coach.should_show(_state(0, false), 0, 3, false), "three unlocked boards hide the coach")
    expect(not Coach.should_show(_state(0, false), 0, 1, true), "today's board hides the coach")
    expect(not Coach.should_show(_state(0, true), 0, 1, false), "dismissed hides the coach")
    expect(not Coach.should_show(_state(3, false), 0, 1, false), "finished coach stays hidden")

    expect(Coach.text_for(0) == "Tap any dot to begin.", "step 0 tip text")
    expect(Coach.text_for(1) == "Now tap a dot joined to it by a line.", "step 1 tip text")
    expect(Coach.text_for(2) == "Use every line once. Dots can be revisited, and Undo is free.", "step 2 tip text")
    expect(Coach.text_for(3) == "", "done step has no tip")

func _check_scene() -> void:
    _clear_files()
    DailyBoard.clear_all()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads for coach test")
    if packed == null:
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame

    expect(app.coach_panel.visible, "coach visible on fresh board 1")
    expect(app.coach_label.text == Coach.text_for(0), "coach shows the step 0 tip")

    app._select_node(2)
    expect(app.coach_label.text == Coach.text_for(1), "coach advances to step 1 after first dot")
    expect(Coach.load_state()["step"] == 1, "step 1 saved after first dot")

    app._select_node(1)
    expect(app.coach_label.text == Coach.text_for(2), "coach advances to step 2 after first line")
    expect(Coach.load_state()["step"] == 2, "step 2 saved after first line")

    app._dismiss_coach()
    expect(not app.coach_panel.visible, "dismiss hides the coach")
    expect(Coach.load_state()["dismissed"] == true, "dismiss is persisted")

    app.queue_free()
    await process_frame

func _run() -> void:
    _check_persistence()
    _check_advance()
    _check_dismiss_and_visibility()
    await _check_scene()
    _clear_files()
    print("One Path coach: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
