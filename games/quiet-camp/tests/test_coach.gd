extends SceneTree
## First-board coach: pure step rules, the saved flag, and the scene flow.

const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


func _blank() -> Array:
    var marks: Array = []
    marks.resize(25)
    marks.fill(0)
    return marks


func _with(marks: Array, index: int, value: int) -> Array:
    var out: Array = marks.duplicate()
    out[index] = value
    return out


func _remove_file(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _clean() -> void:
    DailyBoard.clear_all()
    _remove_file(Progress.FILE_PATH)
    _remove_file(Coach.PATH)


func _check_rules() -> void:
    var blank: Array = _blank()
    var tent: Array = _with(blank, 3, 1)
    var grass: Array = _with(blank, 3, 2)
    var tent_and_grass: Array = _with(tent, 7, 2)

    expect(Coach.advance(0, blank, tent, false) == 1, "placing a tent moves step 1 to 2")
    expect(Coach.advance(0, blank, grass, false) == 0, "grass alone keeps step 1")
    expect(Coach.advance(0, blank, blank, false) == 0, "no change keeps step 1")
    expect(Coach.advance(0, tent, tent, false) == 0, "an existing tent does not count as new")
    expect(Coach.advance(1, tent, tent, false) == 1, "step 2 stays until grass is marked")
    expect(Coach.advance(1, tent, tent_and_grass, false) == 2, "new grass moves step 2 to 3")
    expect(Coach.advance(1, blank, blank, false) == 1, "step 2 never goes back")
    expect(Coach.advance(2, tent_and_grass, tent_and_grass, false) == 2, "step 3 stays until solved")
    expect(Coach.advance(2, blank, blank, false) == 2, "step 3 never goes back")
    expect(Coach.advance(0, blank, tent, true) == 3, "solving finishes from step 1")
    expect(Coach.advance(1, blank, grass, true) == 3, "solving finishes from step 2")
    expect(Coach.advance(2, blank, blank, true) == 3, "solving finishes from step 3")
    expect(Coach.advance(3, blank, blank, false) == 3, "done stays done")
    expect(Coach.advance(3, blank, tent, true) == 3, "done stays done when solved")


func _check_should_show() -> void:
    var fresh: Dictionary = Progress.fresh()
    expect(Coach.should_show(false, fresh, false), "fresh player sees the coach")
    expect(not Coach.should_show(true, fresh, false), "finished coach stays hidden")
    expect(not Coach.should_show(false, fresh, true), "coach hidden on today's board")
    var second: Dictionary = fresh.duplicate(true)
    second["level"] = 1
    expect(not Coach.should_show(false, second, false), "coach hidden on a later clearing")
    var unlocked: Dictionary = fresh.duplicate(true)
    unlocked["unlocked"] = 2
    expect(not Coach.should_show(false, unlocked, false), "returning player who unlocked a board never sees it")


func _check_text() -> void:
    for step in range(3):
        expect(Coach.text_for(step) != "", "step %d has text" % (step + 1))
    expect(Coach.text_for(3) == "", "finished step has no text")


func _check_flag() -> void:
    _clean()
    expect(not Coach.load_done(), "no saved flag means not done")
    expect(Coach.save_done(), "done flag saves")
    expect(Coach.load_done(), "saved flag loads as done")
    var file := FileAccess.open(Coach.PATH, FileAccess.WRITE)
    expect(file != null, "test can write a malformed flag")
    if file != null:
        file.store_string("{not json")
        file.close()
    expect(not Coach.load_done(), "malformed flag means not done")
    _remove_file(Coach.PATH)


func _scene_app(scene: PackedScene) -> Node:
    var app: Node = scene.instantiate()
    root.add_child(app)
    return app


func _run() -> void:
    _check_rules()
    _check_should_show()
    _check_text()
    _check_flag()

    _clean()
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return
    var app: Node = _scene_app(scene)
    await process_frame
    expect(app.coach_step == 0, "fresh first board starts the coach")
    expect(app.coach_label.visible and app.coach_label.text != "", "coach step 1 is shown")
    expect(app.coach_skip.visible, "skip button is shown")

    var tent: int = int(Factory.reference_tents(0)[0])
    app._set_mark(tent, 1)
    expect(app.coach_step == 1, "placing a tent moves the coach to step 2")
    var grass: int = -1
    for i in range(25):
        if i != tent and not app.level["trees"].has(i):
            grass = i
            break
    app._set_mark(grass, 2)
    expect(app.coach_step == 2, "marking grass moves the coach to step 3")
    app._skip_coach()
    expect(app.coach_step == 3 and not app.coach_label.visible and not app.coach_skip.visible,
        "skip hides the coach")
    expect(Coach.load_done(), "skipping is remembered")
    app.queue_free()
    await process_frame

    app = _scene_app(scene)
    await process_frame
    expect(app.coach_step == 3 and not app.coach_label.visible, "a finished coach stays hidden after restart")
    app.queue_free()
    await process_frame

    _remove_file(Coach.PATH)
    var returning: Dictionary = Progress.fresh()
    returning["unlocked"] = 2
    expect(Progress.save(returning), "test can save a returning player's progress")
    app = _scene_app(scene)
    await process_frame
    expect(not app.coach_label.visible and not app.coach_skip.visible,
        "a returning player with an unlocked board never sees the coach")
    app.queue_free()
    await process_frame

    _clean()
    print("test_coach: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
