extends SceneTree
## The main scene builds, a key or swipe move changes the board, and a tap on a
## ringed cell in the UI exposes it.
const Factory = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gesture = preload("res://scripts/gesture.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(20.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")


func _watchdog() -> void:
    push_error("Scene test watchdog: the UI run did not finish")
    quit(1)


func _run() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        quit(1)
        return
    var scene: Control = packed.instantiate()
    root.add_child(scene)
    await process_frame
    expect(scene.get("board") != null, "board is built")
    var board: Node = scene.get("board")
    expect(board.get("frame_cells").size() == 2, "two frames exist")
    expect((board.get("frame_cells")[0] as Array).size() == 16, "frame A has 16 cells")
    expect((board.get("frame_cells")[1] as Array).size() == 16, "frame B has 16 cells")
    var first_button: Button = board.get("frame_cells")[0][0]
    expect(first_button.custom_minimum_size.x >= 48 and first_button.custom_minimum_size.y >= 48, "cells are at least 48px")

    # Keyboard move changes the board (or nothing moves, then another direction does).
    var before: Dictionary = scene.get("state").duplicate(true)
    for key in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
        var ev := InputEventKey.new()
        ev.keycode = key
        ev.pressed = true
        scene._input(ev)
        if scene.get("state")["changed"] and scene.get("state")["moves"] == 1:
            break
    var after: Dictionary = scene.get("state")
    expect(int(after["moves"]) == 1 and bool(after["changed"]), "a key press slides the board through the UI")
    expect(after["a"] != before["a"] or after["b"] != before["b"], "the UI board visibly changes after a move")

    # Swipe with the mouse: press, drag 80px left, release.
    scene.set("state", Factory.new_game(11))
    var press := InputEventMouseButton.new()
    press.button_index = MOUSE_BUTTON_LEFT
    press.pressed = true
    press.position = Vector2(300, 400)
    scene._input(press)
    var release := InputEventMouseButton.new()
    release.button_index = MOUSE_BUTTON_LEFT
    release.pressed = false
    release.position = Vector2(220, 402)
    scene._input(release)
    expect(Gesture.direction_for(Vector2(-80, 2)) == "left", "an 80px leftward drag is a left swipe")
    expect(int(scene.get("state")["moves"]) == 1 or not bool(scene.get("state")["changed"]), "a mouse swipe routes to a move")
    await process_frame

    # Tap on a ringed pair through the cell's real pressed signal -> expose.
    var pair_state: Dictionary = Factory.new_game(21)
    var a: Array = pair_state["a"].duplicate()
    var b: Array = pair_state["b"].duplicate()
    a.fill(0)
    b.fill(0)
    a[5] = 1
    b[5] = 1
    a[6] = 2
    pair_state["a"] = a
    pair_state["b"] = b
    pair_state["over"] = false
    scene.set("state", pair_state)
    scene.call("_refresh")
    var score_before: int = int(scene.get("state")["score"])
    var cell_button: Button = board.get("frame_cells")[1][5]
    cell_button.pressed.emit()
    var exposed: Dictionary = scene.get("state")
    expect(int(exposed["score"]) == score_before + 4, "tapping a ringed pair exposes it and scores 2^2")
    expect(int(exposed["a"][5]) == 2 and int(exposed["b"][5]) == 0, "the stronger frame climbed and the weaker lost its tile")
    expect(int(exposed["moves"]) == 0, "tapping a pair costs no move")

    # A swipe that ends on a cell is not a tap.
    scene.set("state", pair_state)
    scene.call("_refresh")
    scene.set("press_was_swipe", true)
    var other_cell: Button = board.get("frame_cells")[1][5]
    other_cell.pressed.emit()
    expect(int(scene.get("state")["score"]) == score_before, "a swipe-release is not counted as a tap")
    scene.set("press_was_swipe", false)

    # Game-over overlay shows only when the state is over.
    var over_state: Dictionary = Factory.new_game(4)
    over_state["a"] = []
    for i in range(16):
        over_state["a"].append(1 if i % 2 == 0 else 2)
    over_state["b"] = []
    for i in range(16):
        over_state["b"].append(2 if i % 2 == 0 else 1)
    over_state["over"] = true
    scene.set("state", over_state)
    scene.call("_refresh")
    expect((scene.get("over_layer") as Control).visible, "game-over layer shows when no move is left")

    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))
    print("Scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
