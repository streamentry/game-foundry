extends SceneTree
## The transparent touch layer over the journey grid: drags, taps, cancels, focus loss, locking,
## flowering and the hint marks. Real events go through the window, as on a phone.
const Board = preload("res://scripts/big_board.gd")
const Layer = preload("res://scripts/garden_touch.gd")
const SIDE: float = 40.0
const SIZE: int = 5
const BLOOM_LIMIT_MS: int = 2000
var checks: int = 0
var failures: int = 0
var holder: Control
var layer: Layer


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(60.0).timeout.connect(func() -> void:
        push_error("garden touch watchdog")
        quit(1))
    call_deferred("_run")


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _level() -> Dictionary:
    return {"size": SIZE, "clues": [[0, 0, 4], [2, 2, 3]]}


func _centre(col: int, row: int) -> Vector2:
    return layer.get_global_transform() * layer.cell_centre(Vector2i(col, row))


func _press(at: Vector2, pressed: bool) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = pressed
    event.position = at
    event.global_position = at
    root.push_input(event, true)


func _move(at: Vector2) -> void:
    var event := InputEventMouseMotion.new()
    event.position = at
    event.global_position = at
    event.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(event, true)


func _cancel(at: Vector2) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = false
    event.canceled = true
    event.position = at
    event.global_position = at
    root.push_input(event, true)


## A drag from one square to another, with one motion event as a finger would give.
func _drag(from: Vector2i, to: Vector2i) -> void:
    _press(_centre(from.x, from.y), true)
    _move(_centre(to.x, to.y))
    _press(_centre(to.x, to.y), false)


func _tap(at: Vector2i) -> void:
    _press(_centre(at.x, at.y), true)
    _press(_centre(at.x, at.y), false)


## Fresh layer for one case: the signals land in the returned holder arrays.
func _fresh() -> Dictionary:
    _disconnect_all()
    layer.show_level(_level(), [], SIDE)
    # The layer sits in a plain Control here, so it takes its minimum size as n * side.
    layer.size = layer.get_combined_minimum_size()
    layer.locked = false
    var got: Dictionary = {"laid": [], "tapped": []}
    layer.laid.connect(func(rect: Array) -> void: got["laid"].append(rect))
    layer.tapped.connect(func(at: Vector2i) -> void: got["tapped"].append(at))
    return got


func _disconnect_all() -> void:
    for connection in layer.laid.get_connections():
        layer.laid.disconnect(connection["callable"])
    for connection in layer.tapped.get_connections():
        layer.tapped.disconnect(connection["callable"])


func _run() -> void:
    root.size = Vector2i(414, 896)
    holder = Control.new()
    holder.size = Vector2(414, 896)
    root.add_child(holder)
    layer = Layer.new()
    layer.position = Vector2(20, 20)
    holder.add_child(layer)
    await _frames(2)
    _check_drags()
    _check_taps()
    _check_cancels()
    await _check_flower()
    await _check_settle()
    _check_marks()
    _check_identity()
    _disconnect_all()
    layer.queue_free()
    holder.queue_free()
    await _frames(2)
    print("garden touch: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_drags() -> void:
    var got: Dictionary = _fresh()
    _drag(Vector2i(1, 1), Vector2i(3, 2))
    expect(got["laid"] == [[1, 1, 2, 3]], "a drag down and right lays its rectangle")
    got = _fresh()
    _drag(Vector2i(3, 2), Vector2i(1, 1))
    expect(got["laid"] == [[1, 1, 2, 3]], "a drag up and left lays the same rectangle")
    got = _fresh()
    _drag(Vector2i(1, 2), Vector2i(3, 1))
    expect(got["laid"] == [[1, 1, 2, 3]], "a drag up and right lays the same rectangle")
    got = _fresh()
    _drag(Vector2i(3, 1), Vector2i(1, 2))
    expect(got["laid"] == [[1, 1, 2, 3]], "a drag down and left lays the same rectangle")
    expect(got["tapped"].is_empty(), "a drag is not a tap")
    got = _fresh()
    _press(_centre(1, 1), true)
    _move(_centre(2, 1))
    _move(_centre(1, 1))
    _press(_centre(1, 1), false)
    expect(got["laid"].is_empty() and got["tapped"].is_empty(), "a drag back to its first square emits nothing")
    got = _fresh()
    _press(_centre(1, 1), true)
    _move(Vector2(-500.0, 9999.0))
    _press(Vector2(-500.0, 9999.0), false)
    expect(got["laid"] == [[1, 0, SIZE - 1, 2]], "a drag past the edge is clamped to the board")


func _check_taps() -> void:
    var got: Dictionary = _fresh()
    _tap(Vector2i(2, 3))
    expect(got["tapped"] == [Vector2i(2, 3)], "a tap emits tapped with (column, row)")
    expect(got["laid"].is_empty(), "a tap does not lay a rectangle")
    expect(layer.corner == Board.NONE, "a tap leaves the corner to the host")


func _check_cancels() -> void:
    var got: Dictionary = _fresh()
    _press(_centre(1, 1), true)
    _move(_centre(3, 2))
    _cancel(_centre(3, 2))
    _press(_centre(3, 2), false)
    expect(got["laid"].is_empty() and got["tapped"].is_empty(), "a cancelled press emits nothing, nor its release")
    got = _fresh()
    _press(_centre(1, 1), true)
    _move(_centre(3, 2))
    layer.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    _press(_centre(3, 2), false)
    expect(got["laid"].is_empty() and got["tapped"].is_empty(), "losing focus mid-drag emits nothing")
    got = _fresh()
    layer.locked = true
    _drag(Vector2i(1, 1), Vector2i(3, 2))
    expect(got["laid"].is_empty(), "a finished garden takes no drag")
    got["tapped"].clear()
    _tap(Vector2i(2, 2))
    expect(got["tapped"] == [Vector2i(2, 2)] and got["laid"].is_empty(), "but a tap is passed on once, for an answer")
    layer.locked = false


func _check_flower() -> void:
    _fresh()
    layer.flower(false)
    expect(layer.bloom == 1.0, "flower(false) shows the garden in flower at once")
    layer.rest(0.0)
    expect(layer.bloom == 0.0, "rest(0.0) takes the flowers away")
    layer.flower(true)
    expect(layer._flowering != null, "flower(true) starts the flowers growing")
    var started: int = Time.get_ticks_msec()
    while layer.bloom < 1.0 and Time.get_ticks_msec() - started < BLOOM_LIMIT_MS:
        await process_frame
    expect(layer.bloom == 1.0, "flower(true) ends in flower")
    expect(Time.get_ticks_msec() - started < BLOOM_LIMIT_MS, "flower(true) finishes within 2 s")
    layer.rest(0.0)


func _check_settle() -> void:
    _fresh()
    layer.rects = [[0, 0, 1, 2]]
    layer.settle([0, 0, 1, 2], false)
    expect(layer._glow == 0.0, "no glow with Reduce motion")
    layer.settle([0, 0, 1, 2], true)
    expect(layer._glow > 0.0 or layer._settle_tween != null, "a new bed glows")
    var started: int = Time.get_ticks_msec()
    while layer._settle_tween != null and layer._settle_tween.is_running() and Time.get_ticks_msec() - started < BLOOM_LIMIT_MS:
        await process_frame
    expect(layer._glow == 0.0, "the glow ends at rest")
    var square := Button.new()
    root.add_child(square)
    layer.watch_focus(square, Vector2i(2, 1))
    square.grab_focus()
    expect(layer._focused == Vector2i(2, 1), "the focused square is ringed above the beds")
    square.release_focus()
    expect(layer._focused == Vector2i(-1, -1), "and the ring goes with the focus")
    square.queue_free()


func _check_marks() -> void:
    _fresh()
    var index: int = 2 * SIZE + 3
    layer.mark([index], 1)
    expect(layer.marks == [index] and layer.marked_clue == 1, "mark() sets the squares and the clue")
    layer.clear_marks()
    expect(layer.marks.is_empty() and layer.marked_clue == -1, "clear_marks() removes the marks")


func _check_identity() -> void:
    expect(layer.accessibility_name == "", "the layer has no accessibility name")
    expect(layer.focus_mode == Control.FOCUS_NONE and not layer.has_focus(), "the layer takes no focus")
    expect(layer.mouse_filter == Control.MOUSE_FILTER_STOP, "the layer still takes the pointer")
    var plain: Board = Board.new()
    expect(plain.edge == 3.0, "the default big board keeps its 3 px hedge")
    plain.free()
