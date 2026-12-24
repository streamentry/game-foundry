extends SceneTree
## Smoke test real game controls, one correct trajectory, and next board.

const Factory = preload("res://scripts/board_factory.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Progress = preload("res://scripts/progress.gd")
var checks := 0
var failures := 0

func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["level"] == 0, "starts first board")
    expect(app.intro_label.text.find("Brass mirrors") < 0, "board 1 intro does not mention mirrors")
    expect(app.intro_label.text.ends_with("No timer."), "intro always keeps the no-timer line")
    expect(app.current["targets"].size() >= 3, "targets shown")
    expect(app.board.custom_minimum_size.y >= 340, "board large enough to aim")
    expect(app.fire_button.custom_minimum_size.y >= 48, "fire action sufficiently large")
    expect(not app.fire_button.disabled and app.next_button.disabled, "initial action ready")

    app._turn(-5.0)
    expect(float(app.state["angle"]) == -50.0, "turn button adjusts angle")
    app.motion.reduced_motion = true  # the shot lands at once
    app._fire()
    expect(not app.result.is_empty(), "shot actually simulates")
    expect(app.fire_button.disabled and not app.again_button.disabled, "result offers retry")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "attempt saved")

    app._retry()
    expect(app.result.is_empty() and not app.fire_button.disabled, "retry clears previous trajectory")
    expect(app.fire_button.visible and not app.again_button.visible, "retry brings Fire once back")
    app.board.set_aim(Factory.authored_angle(0))
    app.motion.reduced_motion = true  # the shot lands at once
    app._fire()
    expect(app.result["won"], "known physically valid solution clears board")
    expect(not app.next_button.disabled, "next available after genuine win")
    expect(app.onward_button.visible and not app.fire_button.visible and not app.again_button.visible, "a win puts Next board in the main spot")
    app._next()
    expect(app.state["level"] == 1 and app.result.is_empty(), "next advances and resets")
    expect(app.current["name"] == Factory.make(1)["name"], "next board content loads")
    app._previous()
    expect(app.state["level"] == 0, "previous board available")
    Progress.set_level(app.state, 2)
    app._load_level()
    expect(app.current["mirrors"].size() > 0, "board 3 has a mirror")
    expect(app.intro_label.text.find("Brass mirrors reflect it.") >= 0, "board with a mirror intro mentions mirrors")
    Progress.set_level(app.state, 0)
    app._load_level()
    expect(app.intro_label.text.find("Brass mirrors") < 0, "intro drops mirrors again on board 1")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Quiet Shot scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
