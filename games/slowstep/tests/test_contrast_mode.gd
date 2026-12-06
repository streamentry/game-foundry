extends SceneTree
## Slowstep high-contrast checks: the Menu toggle saves the setting, the walk and the
## gallery boards use the heavier marks, the setting survives a relaunch, and the rules
## produce the same walk with the setting on and off.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _make_app(size: Vector2i, text_scale: float) -> Array:
    var vp := SubViewport.new()
    vp.size = size
    vp.gui_embed_subwindows = true
    root.add_child(vp)
    var app = load("res://scenes/main.tscn").instantiate()
    vp.add_child(app)
    await _frames(3)
    app.apply_text_scale(text_scale)
    await _frames(3)
    return [vp, app]


func _run() -> void:
    _wipe()
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp: SubViewport = made[0]
    var app = made[1]
    _check_default_off(app)

    app.contrast_button.pressed.emit()
    await _frames(2)
    _check_on(app)
    expect(bool(Progress.load_saved()["settings"]["high_contrast"]), "turning high contrast on is saved")

    app._clock_base_ms += 2000
    app._on_step_pressed()
    app._clock_base_ms += 2000
    app._on_step_pressed()
    app._clock_base_ms += 2000
    app._on_step_pressed()
    app._clock_base_ms += 2000
    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(int(app.state["steps"]) == 3 and Rules.smudge_count(app.state) == 1,
        "three steps and one smudge are taken with high contrast on")
    var on_strokes: String = var_to_str(Rules.strokes(app.state))
    var on_smudges: String = var_to_str(Rules.smudges(app.state))

    app.queue_free()
    vp.queue_free()
    await _frames(3)
    made = await _make_app(Vector2i(414, 896), 1.0)
    vp = made[0]
    app = made[1]
    expect(app.board.high_contrast and app.view_board.high_contrast, "a relaunch keeps high contrast on")
    expect(app.contrast_button.text == "High contrast: On", "a relaunch shows the On label")
    expect(var_to_str(Rules.strokes(app.state)) == on_strokes, "a relaunch resumes the high-contrast walk unchanged")

    app.contrast_button.pressed.emit()
    await _frames(2)
    _check_off(app)
    expect(not bool(Progress.load_saved()["settings"]["high_contrast"]), "turning high contrast off is saved")
    expect(var_to_str(Rules.strokes(app.state)) == on_strokes and var_to_str(Rules.smudges(app.state)) == on_smudges,
        "turning the setting off leaves the walk unchanged")
    var replayed: Dictionary = Rules.replay(int(app.state["seed"]), str(app.state["pace"]),
        int(app.state["target"]), app.state["events"])
    expect(var_to_str(Rules.strokes(replayed)) == on_strokes, "the rules replay the same strokes with the setting off")
    expect(var_to_str(Rules.smudges(replayed)) == on_smudges, "the rules replay the same smudges with the setting off")

    app.queue_free()
    vp.queue_free()
    await _frames(3)
    _wipe()
    print("Slowstep contrast mode: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_default_off(app) -> void:
    expect(not app.board.high_contrast and not app.view_board.high_contrast, "a fresh install starts with high contrast off")
    expect(is_equal_approx(app.board.loose_wash_alpha(), 0.3), "normal loose wash alpha is 0.3")
    expect(is_equal_approx(app.board.ink_width(), 3.5), "normal ink line is 3.5 px")
    expect(is_equal_approx(app.board.ring_width(), 2.0), "normal smudge ring is 2.0 px")
    expect(app.contrast_button.text == "High contrast: Off", "the Menu button says Off by default")


func _check_on(app) -> void:
    expect(app.board.high_contrast and app.view_board.high_contrast, "the walk and gallery boards use high contrast")
    expect(app.board.loose_wash_alpha() >= 0.5, "high-contrast loose wash alpha is at least 0.5")
    expect(app.board.ink_width() >= 4.5, "high-contrast ink line is at least 4.5 px")
    expect(app.board.ring_width() >= 3.0, "high-contrast smudge ring is at least 3.0 px")
    expect(app.contrast_button.text == "High contrast: On", "the Menu button says On")
    expect(app.backdrop.color == Palette.HC_PAPER, "the page paper switches to the high-contrast paper")
    var normal_box: StyleBoxFlat = app.theme.get_stylebox("normal", "Button")
    expect(normal_box.border_color == Palette.HC_BORDER, "button borders switch to high-contrast ink")
    expect(app.theme.get_color("font_color", "Label") == Palette.HC_INK, "labels switch to high-contrast ink")


func _check_off(app) -> void:
    expect(not app.board.high_contrast and not app.view_board.high_contrast, "turning it off clears high contrast on both boards")
    expect(is_equal_approx(app.board.loose_wash_alpha(), 0.3), "turning it off restores the normal loose wash alpha")
    expect(is_equal_approx(app.board.ink_width(), 3.5), "turning it off restores the normal ink line")
    expect(is_equal_approx(app.board.ring_width(), 2.0), "turning it off restores the normal smudge ring")
    expect(app.contrast_button.text == "High contrast: Off", "the Menu button says Off again")
    expect(app.backdrop.color == Palette.PAPER, "the page paper returns to the normal paper")
