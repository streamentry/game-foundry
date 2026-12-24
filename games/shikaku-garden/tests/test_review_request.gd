extends SceneTree
## The store's own review prompt: only after gardens finished on three different days, only at a
## pause after a finished garden, at most once per release, and never without the native part.
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Factory = preload("res://scripts/level_factory.gd")
const GATE: String = "user://foundry_review_gate.json"
var checks: int = 0
var failures: int = 0
var asked: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(100.0).timeout.connect(func() -> void:
        push_error("FAIL: review watchdog")
        quit(1))
    call_deferred("_run")


func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame


## Every saved file goes, so each case starts as a new player.
func _clean() -> void:
    asked = 0
    var folder := DirAccess.open("user://")
    for file in folder.get_files():
        if file.ends_with(".json") or file.ends_with(".tmp"):
            folder.remove(file)


func _record(extra: Dictionary = {}) -> void:
    var gate: Dictionary = {"count": 2, "days": 2, "day": ReviewBridge.local_day_ordinal() - 1, "attempt_day": 0, "release": 0}
    gate.merge(extra, true)
    var file := FileAccess.open(GATE, FileAccess.WRITE)
    file.store_string(JSON.stringify(gate))
    file.close()


func _gate() -> Dictionary:
    return JSON.parse_string(FileAccess.get_file_as_string(GATE)) if FileAccess.file_exists(GATE) else {}


func _open(native: bool = true) -> Node:
    root.size = Vector2i(414, 896)
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    if native:
        scene.review = ReviewBridge.new(GATE, func() -> bool:
            asked += 1
            return true)
    root.add_child(scene)
    await _settle()
    return scene


func _shut(scene: Node) -> void:
    scene.queue_free()
    await _settle()


func _finish(scene: Node) -> void:
    for bed in Factory.solution(int(scene.state["level"])):
        if not scene.state["rectangles"].has(bed):
            scene._place(bed)
    scene._refresh()


func _finish_big(scene: Node) -> void:
    while scene.big_gardens.puzzle.is_empty():
        await process_frame
    for i in range(400):
        if scene.big_gardens.is_solved():
            return
        scene.big_gardens.hint()


## The rest after a finished garden, without waiting for it.
func _rest(scene: Node) -> void:
    if not scene._review_rest.is_stopped():
        scene._review_rest.stop()
        scene._review_rest.timeout.emit()


func _tap() -> void:
    var tap := InputEventMouseButton.new()
    tap.button_index = MOUSE_BUTTON_LEFT
    tap.pressed = true
    tap.position = Vector2(2, 2)
    root.push_input(tap)


func _run() -> void:
    _clean()
    var scene: Node = await _open()
    _finish(scene)
    _rest(scene)
    expect(asked == 0 and int(_gate().get("days", 0)) == 1, "one day of play is not enough")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    expect(asked == 0 and scene._review_rest.is_stopped(), "never at launch")
    _finish(scene)
    expect(asked == 0, "not in the moment of finishing")
    expect(scene._review_rest.wait_time >= 3.0 and not scene._review_rest.is_stopped(), "but after a quiet pause")
    _rest(scene)
    expect(asked == 1, "asked once the finished garden rests")
    scene._restart()
    _finish(scene)
    _rest(scene)
    expect(asked == 1, "once per release")
    await _shut(scene)
    scene = await _open()
    scene._restart()
    _finish(scene)
    _rest(scene)
    expect(asked == 1, "also after a restart")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    _finish(scene)
    _tap()
    expect(scene._review_rest.is_stopped(), "a tap ends the pause")
    scene._next()
    _rest(scene)
    scene._open_map()
    expect(asked == 0, "never over the next garden, nor from its map")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    _finish(scene)
    _tap()
    scene._open_map()
    expect(asked == 1, "opening the map from a finished garden is a pause")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    scene._open_big()
    await _finish_big(scene)
    expect(int(_gate()["count"]) == 3 and asked == 0, "a big garden counts too")
    scene.big_gardens.close()
    expect(asked == 1, "asked on the way back, from the same budget")
    scene._open_big()
    scene.big_gardens.undo()
    expect(not scene.big_gardens.is_solved(), "Undo opens the finished garden again")
    await _finish_big(scene)
    expect(int(_gate()["count"]) == 3, "the same big garden is counted once")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    scene._place(Factory.solution(0)[0])
    scene._open_big()
    await _finish_big(scene)
    scene.big_gardens.close()
    expect(asked == 0, "never over a journey garden that is half done")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open()
    scene._toggle_daily()
    _finish(scene)
    _rest(scene)
    expect(asked == 1 and int(_gate()["count"]) == 3, "today's board counts as well")
    await _shut(scene)

    _clean()
    _record({"count": 9, "days": 3, "attempt_day": ReviewBridge.local_day_ordinal() - 119, "release": 1})
    scene = await _open()
    _finish(scene)
    _rest(scene)
    expect(asked == 0, "not within 120 days of the last request")
    await _shut(scene)

    _clean()
    _record()
    scene = await _open(false)
    _finish(scene)
    _rest(scene)
    expect(int(_gate()["release"]) == 0, "without the native part the chance is kept")
    await _shut(scene)

    _clean()
    _record({"count": "broken"})
    scene = await _open()
    _finish(scene)
    _rest(scene)
    expect(asked == 0, "a damaged record means no request, and play goes on")
    await _shut(scene)
    _clean()
    print("review checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
