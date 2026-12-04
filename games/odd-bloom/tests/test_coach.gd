extends SceneTree
## Odd Bloom first-board coach: pure step rules, the local save fallbacks, and the real
## scene flow (tips advance on real taps, hide after Next, stay hidden on relaunch and in
## side trips).
const Coach = preload("res://scripts/coach.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


func _clean() -> void:
    for path in [Coach.PATH, Progress.FILE_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    DailyBoard.clear_all()


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Coach.PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _check_advance() -> void:
    expect(Coach.advance(1, 0, false, false) == 1, "no tap keeps the look tip")
    expect(Coach.advance(1, 1, false, false) == 2, "first wrong tap moves to the solve tip")
    expect(Coach.advance(1, 1, true, false) == 3, "a correct first tap moves to the next tip")
    expect(Coach.advance(2, 0, false, false) == 2, "the tip never goes backwards")
    expect(Coach.advance(3, 1, true, true) == 4, "moving on after solving finishes the coach")
    expect(Coach.advance(4, 0, false, false) == 4, "a finished coach stays finished")
    expect(Coach.advance(4, 3, true, true) == 4, "a finished coach ignores later actions")


func _check_text() -> void:
    expect(Coach.text_for(1).begins_with("Tip 1 of 3"), "tip 1 text")
    expect(Coach.text_for(2).begins_with("Tip 2 of 3"), "tip 2 text")
    expect(Coach.text_for(3).begins_with("Tip 3 of 3"), "tip 3 text")
    expect(Coach.text_for(4) == "", "no text after the coach is done")


func _check_load_fallbacks() -> void:
    _clean()
    expect(Coach.load_step() == 1, "missing file loads the first tip")
    _write_raw("not json")
    expect(Coach.load_step() == 1, "bad JSON loads the first tip")
    _write_raw("{\"step\": 9}")
    expect(Coach.load_step() == 1, "out-of-range step loads the first tip")
    _write_raw("{\"step\": 2.5}")
    expect(Coach.load_step() == 1, "fractional step loads the first tip")
    _write_raw("[]")
    expect(Coach.load_step() == 1, "non-dictionary JSON loads the first tip")
    Coach.save_step(3)
    expect(Coach.load_step() == 3, "saved step loads back")
    _clean()


func _check_should_show() -> void:
    expect(Coach.should_show(1, 1, 0, false), "shown on the first board")
    expect(Coach.should_show(1, 2, 0, false), "shown while board 2 is the newest unlock")
    expect(not Coach.should_show(1, 3, 0, false), "hidden once board 3 is unlocked")
    expect(not Coach.should_show(1, 1, 1, false), "hidden on any board after the first")
    expect(not Coach.should_show(1, 1, 0, true), "hidden in a side trip")
    expect(not Coach.should_show(4, 1, 0, false), "hidden once the coach is done")


func _find_button(row: HBoxContainer) -> Button:
    for child in row.get_children():
        if child is Button:
            return child
    return null


func _check_scene() -> void:
    _clean()
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads for coach checks")
    if scene == null:
        return

    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.coach_row.visible, "coach row shows on the first board")
    expect(app.coach_label.text.begins_with("Tip 1 of 3"), "first tip is on screen")
    expect(app.coach_label.get_theme_font_size("font_size") >= 16, "coach text is at least 16 px")
    var got_it: Button = _find_button(app.coach_row)
    expect(got_it != null, "coach row has a Got it button")
    if got_it != null:
        expect(got_it.custom_minimum_size.y >= 44.0, "Got it button keeps the 44 px touch floor")

    var answer: int = int(app.board["answer"])
    var wrong: int = (answer + 1) % int(app.board["count"])
    app._choose(wrong)
    expect(app.coach_label.text.begins_with("Tip 2 of 3"), "a wrong tap advances to tip 2")
    app._choose(answer)
    expect(app.coach_label.text.begins_with("Tip 3 of 3"), "solving advances to tip 3")
    app._next()
    expect(not app.coach_row.visible, "Next hides the coach")
    expect(Coach.load_step() == Coach.DONE, "finished coach is saved")

    app.queue_free()
    await process_frame
    _clean_progress_only()
    app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.coach_step == Coach.DONE, "relaunch keeps the finished coach")
    expect(not app.coach_row.visible, "coach stays hidden after relaunch")
    app.queue_free()
    await process_frame

    _clean()
    app = scene.instantiate()
    root.add_child(app)
    await process_frame
    app._toggle_practice()
    expect(not app.coach_row.visible, "coach is hidden during practice")
    app._toggle_practice()
    expect(app.coach_row.visible, "coach returns on journey board one")
    expect(app.coach_label.text.begins_with("Tip 1 of 3"), "tip 1 returns after practice")
    app.queue_free()
    await process_frame


func _clean_progress_only() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _check_advance()
    _check_text()
    _check_load_fallbacks()
    _check_should_show()
    await _check_scene()
    _clean()
    print("Odd Bloom coach: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
