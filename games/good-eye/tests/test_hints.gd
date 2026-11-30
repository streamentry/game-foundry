extends SceneTree
## Good Eye hints: every built-in level can be finished by reveal hints alone, each reveal
## is one Turn or Move press, a hint never reports a mistake, Practice and Daily shapes work
## too, and the real scene's Hint button nudges first, makes one press on the second, and is
## off once the cut is made.
const Factory = preload("res://scripts/shape_factory.gd")
const Geometry = preload("res://scripts/split_geometry.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(180.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Save.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SAVE_PATH))


func _run() -> void:
    _clean()
    for index in range(Factory.COUNT):
        _check_level(index)
    _check_never_mistake()
    _check_other_shapes()
    await _check_scene()
    _clean()
    print("good eye hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Presses hints make from (angle, offset) until the hint reports "none".
func _walk(shape: PackedVector2Array, angle: float, offset: float) -> Dictionary:
    var presses := 0
    var ok := true
    var finished := false
    while presses <= 60:
        var hint: Dictionary = Hints.next_hint(shape, angle, offset)
        if hint["kind"] == "none":
            finished = true
            break
        if hint["kind"] != "reveal" or str(hint["text"]).is_empty() \
                or str(hint["reveal_text"]).is_empty() or not hint.has("step"):
            ok = false
            break
        var moved: Dictionary = Hints.apply_step(angle, offset, hint["step"])
        var angle_changed: bool = absf(float(moved["angle"]) - angle) > 0.0001
        var offset_changed: bool = absf(float(moved["offset"]) - offset) > 0.0001
        if angle_changed == offset_changed:
            ok = false
            break
        angle = float(moved["angle"])
        offset = float(moved["offset"])
        presses += 1
    return {"ok": ok and finished, "presses": presses, "angle": angle, "offset": offset}


func _check_level(index: int) -> void:
    var shape := Factory.make_level(index)
    var target := Factory.level_target(index)
    var best: Dictionary = Factory.reference_solution(index)
    var walk := _walk(shape, 0.0, 0.0)
    var result: Dictionary = Geometry.evaluate(shape, walk["angle"], walk["offset"])
    expect(walk["ok"], "level %d: hints run to an even-as-possible line" % (index + 1))
    expect(result.get("valid", false) and float(result["error"]) <= target,
        "level %d: the hinted line is within its target" % (index + 1))
    expect(result.get("valid", false) and absf(float(result["error"]) - float(best["error"])) < 0.000001,
        "level %d: hints reach the best reachable cut" % (index + 1))
    expect(walk["presses"] <= 60, "level %d: a sensible number of presses (%d)" % [index + 1, walk["presses"]])


func _check_never_mistake() -> void:
    var shape := Factory.make_level(0)
    for angle in [-90.0, -30.0, 0.0, 45.0, 80.0]:
        for offset in [-0.26, -0.1, 0.0, 0.13, 0.26]:
            var kind := str(Hints.next_hint(shape, angle, offset)["kind"])
            expect(kind != "mistake", "a line at %s, %s is never a mistake" % [angle, offset])


func _check_other_shapes() -> void:
    var practice := Factory.make(12345)
    var daily := Factory.make(Model.daily_seed("2026-11-29", 0))
    for shape in [practice, daily]:
        var walk := _walk(shape, 0.0, 0.0)
        expect(walk["ok"], "a Practice or Daily shape gets hints to the end")
    # A tapped line sits off the button grid; hints still finish from there.
    var tapped := _walk(Factory.make_level(0), 0.0, 0.0123)
    expect(tapped["ok"], "hints finish from a tapped, off-grid line")


func _check_scene() -> void:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(buttons.size() == 1, "one Hint button")
    if buttons.size() != 1:
        scene.queue_free()
        await process_frame
        return
    var hint_button: Button = buttons[0]
    expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")

    var board = scene.board
    var start_angle: float = board.angle_degrees
    var start_offset: float = board.offset
    hint_button.pressed.emit()
    expect(board.angle_degrees == start_angle and board.offset == start_offset,
        "first press only shows where to look")
    expect(scene.status_label.text.begins_with("Look at"), "first press explains where to look")
    hint_button.pressed.emit()
    var angle_changed: bool = absf(board.angle_degrees - start_angle) > 0.0001
    var offset_changed: bool = absf(board.offset - start_offset) > 0.0001
    expect(angle_changed != offset_changed, "second press makes exactly one Turn or Move")
    expect(scene.status_label.text.contains("was pressed for you"), "the reveal says what changed")
    expect(HintLog.used("level-1") == 1, "the reveal is counted under the level key")

    var guard := 0
    while guard < 80 and Hints.next_hint(board.shape, board.angle_degrees, board.offset)["kind"] != "none":
        hint_button.pressed.emit()
        hint_button.pressed.emit()
        guard += 1
    hint_button.pressed.emit()
    expect(scene.status_label.text.contains("as close to even"), "hints stop at the best reachable line")
    scene._cut_shape()
    expect(Model.level_passed(scene.state, 0), "the hinted line passes level one")
    expect(scene.status_label.text.contains("Solved with"), "the result notes the hints used")
    expect(hint_button.disabled, "Hint is off once the cut is made")

    scene._switch_mode("daily")
    var daily_key := "daily-%s-1" % scene.state["daily_day"]
    expect(not hint_button.disabled, "Hint is available in Daily five")
    var d_angle: float = board.angle_degrees
    var d_offset: float = board.offset
    hint_button.pressed.emit()
    expect(board.angle_degrees == d_angle and board.offset == d_offset, "Daily nudge changes nothing")
    hint_button.pressed.emit()
    var d_angle_changed: bool = absf(board.angle_degrees - d_angle) > 0.0001
    var d_offset_changed: bool = absf(board.offset - d_offset) > 0.0001
    expect(d_angle_changed != d_offset_changed, "Daily reveal makes exactly one press")
    expect(HintLog.used(daily_key) == 1, "Daily reveals are counted under their own round key")

    scene.queue_free()
    await process_frame
