extends SceneTree
## Slowstep scene checks: the main scene builds its controls, Step and the space bar
## paint, length and settings take effect, the gallery saves and deletes walks, the
## board takes touches without scrolling the page, and the walk resumes after restart.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Copy = preload("res://scripts/copy.gd")
const Painting = preload("res://scripts/painting.gd")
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
    await _first_step_check()
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp: SubViewport = made[0]
    var app = made[1]
    expect(app.step_button.custom_minimum_size.y >= 96.0, "step button is large")
    expect(app.board.is_in_group("board") and app.board.accessibility_name != "", "board is named for assistive tech")
    expect(app.step_button.is_in_group("primary") and app.menu_button.is_in_group("primary"), "Step and Menu are primary controls")
    expect(not app.overlay.visible, "first run opens straight onto the walk")
    expect(app.step_button.visible and not app.step_button.disabled, "first run has Step enabled")
    expect(app.message_label.text == Copy.FIRST_STEP, "first run shows the first-step prompt")
    expect(Rules.strokes(app.state).is_empty(), "a new install starts with no strokes")

    app._show_overlay()
    expect(app.overlay.visible, "How to play opens from Menu")
    app.overlay_button.pressed.emit()
    expect(not app.overlay.visible, "Start walking dismisses How to play")
    expect(bool(Progress.load_saved()["settings"]["intro_seen"]), "dismissing How to play is remembered")

    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(Rules.smudge_count(app.state) == 0, "leaving the app before a walk starts does nothing")
    app.length_buttons["short"].pressed.emit()
    expect(int(app.state["target"]) == 20, "choosing Short sets a 20-step walk before it starts")
    expect(app.length_row.visible, "length buttons show before a walk starts")
    app.step_button.pressed.emit()
    expect(Rules.strokes(app.state).size() == 1, "pressing Step paints one stroke")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "pressing Step saves the walk")
    app.length_buttons["long"].pressed.emit()
    expect(str(app.data["length"]) == "short", "walk length cannot change in the middle of a walk")
    expect(not app.length_row.visible and app.walk_caption.text == "Short walk, 20 steps. Landscape: %s." % Painting.display_name(int(app.state["seed"])),
        "during a walk the length is a label, not buttons")
    expect(not app.new_walk_button.visible, "New walk is hidden during a walk")

    app._clock_base_ms += 2000
    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(Rules.smudge_count(app.state) == 1, "leaving the app during a walk smudges the painting")
    app._clock_base_ms += 2000
    app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    expect(Rules.smudge_count(app.state) == 2, "pausing the app during a walk also smudges")
    app._clock_base_ms += 2000
    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(Rules.smudge_count(app.state) == 3, "each time the app is left, one more smudge")

    app._on_restart_requested()
    expect(app.restart_panel.visible, "restart asks for confirmation in the Menu")
    app._on_restart_kept()
    expect(not app.restart_panel.visible and not app.restart_button.disabled, "keeping the walk closes the confirmation")
    var walk_before: int = int(app.data["walk_number"])
    app._on_restart_requested()
    app._on_restart_confirmed()
    expect(int(app.data["walk_number"]) == walk_before + 1 and Rules.strokes(app.state).is_empty(),
        "confirmed restart begins a new walk and the painting so far is lost")
    app.length_buttons["short"].pressed.emit()
    app.step_button.pressed.emit()
    app._clock_base_ms += 2000
    app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    expect(Rules.smudge_count(app.state) == 1, "after a restart leaving the app smudges again")

    var space := InputEventKey.new()
    space.keycode = KEY_SPACE
    space.physical_keycode = KEY_SPACE
    space.pressed = true
    app._clock_base_ms += 2000
    app._input(space)
    expect(int(app.state["steps"]) == 2, "the space bar takes a step when the walk page is showing")

    app._show_page("menu")
    app._on_pace_pressed("slow")
    expect(str(app.data["settings"]["pace"]) == "slow", "pace is saved as a setting")
    expect(str(app.state["pace"]) == "normal", "a walk in progress keeps its own pace")
    app._show_page("walk")

    app.apply_text_scale(1.5)
    await _frames(2)
    expect(app.message_label.get_theme_font_size("font_size") >= 33, "150% text enlarges message text to 33 px or more")
    app.apply_text_scale(1.0)

    app._on_motion_pressed()
    expect(app.board.motion == false, "reduce motion turns off board motion")
    var with_motion: String = var_to_str(Rules.add_step(Rules.new_walk(Rules.seed_for_walk(2), "normal", 20), 0.0)["state"])
    app._on_motion_pressed()
    expect(app.board.motion == true, "turning reduce motion off restores board motion")
    expect(var_to_str(Rules.add_step(Rules.new_walk(Rules.seed_for_walk(2), "normal", 20), 0.0)["state"]) == with_motion,
        "a seeded rules outcome is identical with reduce motion on and off")

    app._on_restart_requested()
    app._on_restart_confirmed()
    app._on_length_pressed("short")
    var finished_before: int = (app.data["walks"] as Array).size()
    for i in range(20):
        app._clock_base_ms += 2000
        app._on_step_pressed()
    expect(Rules.is_done(app.state), "a Short walk finishes after 20 steps")
    expect(app.step_button.disabled and app.step_button.text == "Walk finished", "a finished walk locks the Step button")
    expect((app.data["walks"] as Array).size() == finished_before + 1, "a finished walk is saved to the gallery")
    expect(app.message_label.text.contains("Saved to the Gallery"), "the finished message says the walk was saved")

    app._show_page("gallery")
    await _frames(2)
    expect(app.gallery_list.get_child_count() >= 1, "the gallery lists saved walks")
    var saved_n: int = int(app.data["walks"][app.data["walks"].size() - 1]["n"])
    app._open_painting(saved_n)
    expect(app.view_board.strokes.size() == 20, "a saved painting is redrawn with all 20 strokes")
    expect(app.view_board.is_in_group("board"), "the redrawn painting is named and grouped")
    app._on_delete_requested()
    expect(app.confirm_panel.visible, "delete asks for confirmation first")
    app._on_keep_pressed()
    expect(not app.confirm_panel.visible and not Gallery.find(app.data, saved_n).is_empty(), "keeping a painting leaves it in the gallery")
    app._on_delete_requested()
    app._on_delete_confirmed()
    expect(Gallery.find(app.data, saved_n).is_empty(), "confirmed delete removes the painting")

    app.capture_play_state()
    expect(Rules.strokes(app.state).size() == 8, "play-state capture paints eight strokes")
    expect(Rules.clean_count(app.state) == 8, "every play-state capture step is clean (inside the cadence band)")
    expect(not app.overlay.visible and app.pages["walk"].visible, "play-state capture leaves the walk page with no overlay")
    var before_restart: String = var_to_str(_without_prompt(app.state))
    app.queue_free()
    vp.queue_free()
    await _frames(3)
    var made_again: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp2: SubViewport = made_again[0]
    var resumed = made_again[1]
    # The on-screen prompt is transient and not saved, so it is left out of the comparison.
    expect(var_to_str(_without_prompt(resumed.state)) == before_restart, "a relaunch resumes the same walk")
    resumed.queue_free()
    vp2.queue_free()
    await _frames(3)

    await _overlay_check()
    await _touch_check()
    await _recovered_check()
    _wipe()
    print("Slowstep scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


## A fresh install opens onto the walk; the first Step paints one stroke and is remembered.
func _first_step_check() -> void:
    _wipe()
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp: SubViewport = made[0]
    var app = made[1]
    expect(not app.overlay.visible and app.message_label.text == Copy.FIRST_STEP,
        "a fresh install opens onto the walk with the first-step prompt")
    app.step_button.pressed.emit()
    expect(Rules.strokes(app.state).size() == 1, "the first Step paints exactly one stroke")
    expect(bool(Progress.load_saved()["settings"]["intro_seen"]), "the first step is remembered")
    expect(app.message_label.text != Copy.FIRST_STEP, "after the first step the first-step prompt is gone")
    app.queue_free()
    vp.queue_free()
    await _frames(3)
    _wipe()


## An unreadable save starts a fresh page and says so until the first step.
func _recovered_check() -> void:
    _wipe()
    var garbage := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    garbage.store_string("{not json")
    garbage.close()
    var made: Array = await _make_app(Vector2i(414, 896), 1.0)
    var vp: SubViewport = made[0]
    var app = made[1]
    expect(app.message_label.text == Copy.SAVE_RECOVERED, "an unreadable save shows the recovery notice")
    app.step_button.pressed.emit()
    expect(app.message_label.text != Copy.SAVE_RECOVERED, "the recovery notice goes after the first step")
    app.queue_free()
    vp.queue_free()
    await _frames(3)
    _wipe()


## The first-run How to play card is sized to its text. At 100% text the card is well
## under the screen and its button sits right under the text; at 150% on a small
## phone the card stays inside the screen and the button is fully on screen.
func _overlay_check() -> void:
    var cases: Array = [
        [Vector2i(390, 844), 1.0], [Vector2i(414, 896), 1.0], [Vector2i(320, 568), 1.5],
    ]
    for case in cases:
        var size: Vector2i = case[0]
        var scale: float = case[1]
        var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
        var made: Array = await _make_app(size, scale)
        var vp: SubViewport = made[0]
        var app = made[1]
        app._show_overlay()
        await _frames(4)
        var card: Rect2 = app.overlay.get_global_rect()
        var text: Rect2 = app.overlay_body.get_global_rect()
        var button: Rect2 = app.overlay_button.get_global_rect()
        var screen := Vector2(size)
        expect(app.overlay_button.is_in_group("primary"), "%s: How to play button is primary" % tag)
        expect(button.position.y >= 0.0 and button.end.y <= screen.y, "%s: How to play button fully on screen" % tag)
        if scale == 1.0:
            expect(card.size.y < 0.7 * screen.y, "%s: card under 70%% of the screen (%.0f px)" % [tag, card.size.y])
            expect(button.position.y - text.end.y <= 40.0 and button.position.y >= text.end.y,
                "%s: button within 40 px under the text (gap %.0f px)" % [tag, button.position.y - text.end.y])
        else:
            expect(card.size.y <= 0.9 * screen.y + 0.5, "%s: card at most 90%% of the screen (%.0f px)" % [tag, card.size.y])
            expect(card.position.y >= 0.0 and card.end.y <= screen.y, "%s: card on screen" % tag)
        app.queue_free()
        vp.queue_free()
        await _frames(3)


func _without_prompt(state: Dictionary) -> Dictionary:
    var copy: Dictionary = state.duplicate()
    copy["prompt"] = {}
    return copy


## A touch drag over the painting must not scroll the page, and the board must receive it.
func _touch_check() -> void:
    var made: Array = await _make_app(Vector2i(320, 568), 1.5)
    var vp: SubViewport = made[0]
    var app = made[1]
    app._dismiss_overlay()
    await _frames(3)
    var scroll: ScrollContainer = null
    for child in app.pages["walk"].get_children():
        if child is ScrollContainer:
            scroll = child
    expect(scroll != null, "the walk page has a scroll area")
    if scroll == null:
        vp.queue_free()
        return
    var bar: VScrollBar = scroll.get_v_scroll_bar()
    expect(bar.max_value > bar.page, "at 150% text the page can scroll, so the touch test is meaningful")
    var before: int = scroll.scroll_vertical
    var centre: Vector2 = app.board.get_global_rect().get_center()
    var down := InputEventScreenTouch.new()
    down.position = centre
    down.pressed = true
    down.index = 0
    vp.push_input(down)
    await _frames(2)
    for i in range(6):
        var drag := InputEventScreenDrag.new()
        drag.position = centre - Vector2(0.0, 20.0 * (i + 1))
        drag.relative = Vector2(0.0, -20.0)
        drag.index = 0
        vp.push_input(drag)
        await _frames(2)
    var up := InputEventScreenTouch.new()
    up.position = centre - Vector2(0.0, 120.0)
    up.pressed = false
    up.index = 0
    vp.push_input(up)
    await _frames(2)
    expect(app.board.gesture_count > 0, "the board receives the touch gesture")
    expect(scroll.scroll_vertical == before, "a touch drag over the painting does not scroll the page")
    app.queue_free()
    vp.queue_free()
    await _frames(3)
