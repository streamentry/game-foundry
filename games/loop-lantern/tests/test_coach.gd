extends SceneTree
## First-loop coach: pure step machine, persisted done flag, the real scene's steps
## from select to solve, persistence across a fresh scene, and text size.
const Coach = preload("res://scripts/coach.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const DAILY_PATH := "user://daily_board.json"
var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _cleanup() -> void:
    Coach.clear()
    _remove(Progress.FILE_PATH)
    _remove(Progress.FILE_PATH + ".tmp")
    _remove(DAILY_PATH)

func _write(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _check_advance() -> void:
    expect(Coach.advance(0, "select") == 1, "select on step 0 moves to draw")
    expect(Coach.advance(1, "draw") == 2, "draw on step 1 moves to solve")
    expect(Coach.advance(2, "draw") == 2, "draw on step 2 stays on solve")
    expect(Coach.advance(0, "solved") == 3, "solved from step 0 finishes the coach")
    expect(Coach.advance(1, "solved") == 3, "solved from step 1 finishes the coach")
    expect(Coach.advance(2, "solved") == 3, "solved from step 2 finishes the coach")
    expect(Coach.advance(0, "draw") == 0, "draw on step 0 stays on select")
    expect(Coach.advance(1, "select") == 1, "select on step 1 stays on draw")
    expect(Coach.advance(0, "unknown") == 0, "unknown event leaves step 0 unchanged")
    expect(Coach.advance(2, "bogus") == 2, "unknown event leaves step 2 unchanged")
    expect(Coach.advance(3, "select") == 3, "finished coach never moves back")

func _check_persistence() -> void:
    Coach.clear()
    expect(not Coach.load_done(), "no coach file means not done")
    Coach.save_done()
    expect(Coach.load_done(), "saved done flag loads as done")
    _write(Coach.PATH, "nonsense")
    expect(not Coach.load_done(), "malformed coach file counts as not done")
    Coach.clear()
    expect(not FileAccess.file_exists(Coach.PATH), "clear removes the coach file")

func _settle() -> void:
    for i in range(4):
        await process_frame

func _check_scene() -> void:
    Coach.clear()
    _remove(Progress.FILE_PATH)
    _remove(DAILY_PATH)
    var packed: PackedScene = load("res://scenes/main.tscn")
    var app = packed.instantiate()
    root.add_child(app)
    await _settle()
    expect(app.coach_label.visible, "coach shows on a fresh first board")
    expect(app.coach_label.text == Coach.text(0), "coach starts on the select step")
    expect(app.coach_kicker.visible, "coach kicker shows on a fresh first board")

    app._select_cell(4)
    expect(app.coach_step == 1, "selecting a square moves the coach to draw")
    expect(app.coach_label.text == Coach.text(1), "coach text follows the draw step")

    app._toggle(0)
    expect(app.coach_step == 2, "drawing a side moves the coach to solve")
    expect(app.coach_label.visible, "coach stays visible while solving")
    expect(app.coach_label.text == Coach.text(2), "coach text follows the solve step")

    app._restart()
    for id in Factory.reference_edges(0):
        app._set_entry(int(id), 1)
    expect(_solved(app), "reference edges solve board 0")
    expect(app.coach_step == 3, "closing the loop finishes the coach")
    expect(not app.coach_label.visible and not app.coach_kicker.visible, "finished coach hides its labels")
    expect(Coach.load_done(), "finished coach is saved")

    app.queue_free()
    await _settle()
    var again = packed.instantiate()
    root.add_child(again)
    await _settle()
    expect(again.coach_step == 3, "a fresh scene starts with the coach finished")
    expect(not again.coach_label.visible, "a fresh scene hides the finished coach")
    again.queue_free()
    await _settle()

func _solved(app) -> bool:
    return Rules.complete(app.level, app.state["entries"])

func _check_text_size() -> void:
    Coach.clear()
    _remove(Progress.FILE_PATH)
    var app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _settle()
    var kicker_px: int = app.coach_kicker.get_theme_font_size("font_size")
    var label_px: int = app.coach_label.get_theme_font_size("font_size")
    expect(kicker_px >= 16, "coach kicker text is at least 16 px (%d)" % kicker_px)
    expect(label_px >= 16, "coach text is at least 16 px (%d)" % label_px)
    app.queue_free()
    await _settle()

func _run() -> void:
    _cleanup()
    _check_advance()
    _check_persistence()
    await _check_scene()
    await _check_text_size()
    _cleanup()
    print("coach checks=%d failures=%d" % [count, errors])
    quit(1 if errors else 0)
