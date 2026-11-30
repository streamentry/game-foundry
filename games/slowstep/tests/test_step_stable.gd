extends SceneTree
## Step stability: the Step button must stay where it is, to within 1 px, from before
## the first step through the walk, after the length chooser hides, after prompts and
## hints change and after a pause/resume. Every step is a real click at the position
## the player saw before the walk began, so a moving button makes taps miss.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")

const SIZES: Array = [
    Vector2i(390, 844), Vector2i(320, 568), Vector2i(414, 896), Vector2i(844, 390), Vector2i(896, 414),
]
const SCALES: Array = [1.0, 1.5]
const TOLERANCE: float = 1.0
const STEP_GAP_MS: int = 2000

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


func _click(vp: SubViewport, point: Vector2) -> void:
    var down := InputEventMouseButton.new()
    down.position = point
    down.global_position = point
    down.button_index = MOUSE_BUTTON_LEFT
    down.button_mask = MOUSE_BUTTON_MASK_LEFT
    down.pressed = true
    vp.push_input(down)
    await _frames(2)
    var up := InputEventMouseButton.new()
    up.position = point
    up.global_position = point
    up.button_index = MOUSE_BUTTON_LEFT
    up.button_mask = 0
    up.pressed = false
    vp.push_input(up)
    await _frames(3)


## Scrolls every enclosing ScrollContainer so the control is on screen, as a player would.
func _reveal(control: Control) -> void:
    var node: Node = control.get_parent()
    while node != null:
        if node is ScrollContainer:
            (node as ScrollContainer).ensure_control_visible(control)
        node = node.get_parent()
    await _frames(3)


func _same_rect(a: Rect2, b: Rect2) -> bool:
    return absf(a.position.x - b.position.x) <= TOLERANCE and absf(a.position.y - b.position.y) <= TOLERANCE \
        and absf(a.size.x - b.size.x) <= TOLERANCE and absf(a.size.y - b.size.y) <= TOLERANCE


func _run() -> void:
    for size in SIZES:
        for scale in SCALES:
            await _check_case(size, scale)
    _wipe()
    print("Step stability: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_case(size: Vector2i, scale: float) -> void:
    _wipe()
    var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
    var vp := SubViewport.new()
    vp.size = size
    vp.gui_embed_subwindows = true
    root.add_child(vp)
    var app = load("res://scenes/main.tscn").instantiate()
    vp.add_child(app)
    await _frames(3)
    app.apply_text_scale(scale)
    await _frames(4)
    if app.overlay.visible:
        await _click(vp, app.overlay_button.get_global_rect().get_center())
    expect(not app.overlay.visible, "%s: How to play dismissed by a click" % tag)
    await _reveal(app.length_buttons["short"])
    await _click(vp, app.length_buttons["short"].get_global_rect().get_center())
    expect(app.length_row.visible and str(app.data["length"]) == "short", "%s: Short chosen before the walk" % tag)
    await _frames(2)

    await _reveal(app.step_button)
    var tap_point: Vector2 = app.step_button.get_global_rect().get_center()
    var rect_before: Rect2 = app.step_button.get_global_rect()
    var steps_done: int = 0
    for n in [1, 2, 5]:
        while steps_done < n:
            app._clock_base_ms += STEP_GAP_MS
            await _click(vp, tap_point)
            steps_done += 1
            expect(Rules.strokes(app.state).size() == steps_done,
                "%s: tap %d at the Step position counted (strokes %d)" % [tag, steps_done, Rules.strokes(app.state).size()])
        await _frames(3)
        var rect_now: Rect2 = app.step_button.get_global_rect()
        expect(_same_rect(rect_before, rect_now),
            "%s: Step rect unchanged after step %d (was %s, now %s)" % [tag, n, rect_before, rect_now])
        if n == 1:
            expect(not app.length_row.visible, "%s: length chooser hidden after the first step" % tag)

    app._clock_base_ms += STEP_GAP_MS
    app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    await _frames(3)
    expect(_same_rect(rect_before, app.step_button.get_global_rect()), "%s: Step rect unchanged after pause" % tag)
    app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
    await _frames(3)
    expect(_same_rect(rect_before, app.step_button.get_global_rect()), "%s: Step rect unchanged after resume" % tag)
    app._clock_base_ms += STEP_GAP_MS
    await _click(vp, tap_point)
    expect(Rules.strokes(app.state).size() == steps_done + 1, "%s: a tap after resume still lands on Step" % tag)

    app.queue_free()
    vp.queue_free()
    await _frames(3)
