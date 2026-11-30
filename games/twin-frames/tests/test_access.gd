extends SceneTree
## Accessibility and motion: every visible button and every board cell has a
## spoken name, a cell's name follows its state, reduce motion stops the tile
## pop, and the pop always returns to rest.
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("Access test watchdog: the run did not finish")
        quit(1))
    call_deferred("_run")


func _settle() -> void:
    await process_frame
    await process_frame


func _zeros() -> Array:
    var out: Array = []
    for i in range(Rules.CELLS):
        out.append(0)
    return out


func _single_tile() -> Dictionary:
    var st: Dictionary = Rules.new_game(3)
    var a: Array = _zeros()
    a[0] = 1
    st["a"] = a
    st["b"] = _zeros()
    st["moves"] = 0
    st["score"] = 0
    st["history"] = []
    st["changed"] = false
    st["over"] = false
    return st


## Every visible BaseButton under `node`, skipping hidden branches.
func _visible_buttons(node: Node, out: Array) -> Array:
    for child in node.get_children():
        if child is Control and not (child as Control).is_visible_in_tree():
            continue
        if child is BaseButton:
            out.append(child)
        _visible_buttons(child, out)
    return out


func _names(board: Node) -> Array:
    var out: Array = []
    for frame in range(2):
        for button in board.get("frame_cells")[frame]:
            out.append((button as Button).accessibility_name)
    return out


func _run() -> void:
    var packed: PackedScene = load("res://scenes/main.tscn")
    var scene: Control = packed.instantiate()
    root.add_child(scene)
    scene.set("persist", false)
    await _settle()
    var board: Control = scene.get("board")

    # Every visible button has a spoken name, with the help and game-over layers shown too.
    var buttons: Array = _visible_buttons(scene, [])
    expect(buttons.size() >= 8, "the main screen shows its controls (%d buttons)" % buttons.size())
    for button in buttons:
        expect((button as Button).accessibility_name != "", "button has an accessible name: '%s'" % (button as Button).text)
    (scene.get("help_layer") as Control).visible = true
    scene.call("_refresh")
    await _settle()
    var help_buttons: Array = _visible_buttons(scene, [])
    expect(help_buttons.size() > buttons.size(), "the How to play layer adds controls")
    for button in help_buttons:
        expect((button as Button).accessibility_name != "", "help button has an accessible name: '%s'" % (button as Button).text)
    (scene.get("help_layer") as Control).visible = false
    var over_state: Dictionary = _single_tile()
    over_state["over"] = true
    scene.set("state", over_state)
    scene.call("_refresh")
    await _settle()
    for button in _visible_buttons(scene, []):
        expect((button as Button).accessibility_name != "", "game-over button has an accessible name: '%s'" % (button as Button).text)

    # Every board cell has a name, and a cell's name follows a move that changes it.
    scene.set("state", _single_tile())
    scene.call("_refresh")
    await _settle()
    var before: Array = _names(board)
    expect(before.size() == 32, "both frames expose 32 named cells")
    for name in before:
        expect(str(name) != "", "every board cell has a name")
    expect(str(before[0]).contains("empty") == false and str(before[0]).contains("Pinhole"), "the tile cell is named with its tier (%s)" % before[0])
    scene.call("move", "right")
    scene.call("move", "down")
    var after: Array = _names(board)
    expect(before != after, "cell names change after a move")
    expect(str(after[15]).contains("Pinhole") and str(after[15]).contains("row 4, column 4"), "the tile's new cell is named (%s)" % after[15])
    expect(str(after[0]).contains("empty"), "the cell it left is named empty (%s)" % after[0])

    # Let the pops from the moves above finish before testing reduce motion.
    var settle_wait: SceneTreeTimer = create_timer(0.5)
    await settle_wait.timeout

    # Reduce motion: no tile pop at all.
    scene.set("reduce_motion", true)
    scene.set("state", _single_tile())
    scene.call("_refresh")
    scene.call("move", "right")
    var still: bool = true
    for button in board.get("frame_cells")[0]:
        if not (button as Control).scale.is_equal_approx(Vector2.ONE):
            still = false
    expect(still, "with reduce motion on, no cell pops after a move")

    # Motion on: the new tile pops, then every cell returns to rest.
    scene.set("reduce_motion", false)
    scene.set("state", _single_tile())
    scene.call("_refresh")
    scene.call("move", "right")
    var popped: bool = false
    for button in board.get("frame_cells")[0]:
        if (button as Control).scale.x < 1.0:
            popped = true
    expect(popped, "with motion on, the new tile pops")
    var rest_wait: SceneTreeTimer = create_timer(0.6)
    await rest_wait.timeout
    var settled: bool = true
    for frame in range(2):
        for button in board.get("frame_cells")[frame]:
            if not (button as Control).scale.is_equal_approx(Vector2.ONE):
                settled = false
    expect(settled, "every cell returns to its exact rest scale after the pop")

    print("Access: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
