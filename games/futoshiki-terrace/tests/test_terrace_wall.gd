extends SceneTree
## The terrace wall: closes around the board on solve (main.gd, wall_progress).
## Checks the real scene: reduced motion closes it at once, Undo / Restart / a new
## board reopen it, the animated path starts open and ends exactly closed, and an
## unsolved board never shows any of it. Also checks the rail geometry helpers.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const RANDOM_ENTRIES := 300
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("terrace wall watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## A fresh, blank copy of `board`, loaded in the scene.
func _fresh_board(scene: Node, board: int) -> void:
    Progress.set_level(scene.state, board)
    scene.state["unlocked"] = 1
    scene._load_level()
    scene._restart()


func _open_cells(scene: Node) -> Array:
    var givens: Dictionary = Rules.givens(scene.level)
    var open: Array = []
    for i in range(16):
        if not givens.has(i):
            open.append(i)
    return open


## Enters every open square except the last one, from the reference answer.
func _fill_but_last(scene: Node, board: int) -> int:
    var answer: Array = Factory.reference_answer(board)
    var open: Array = _open_cells(scene)
    for k in range(open.size() - 1):
        scene._select(open[k])
        scene._enter(int(answer[open[k]]))
    return open[open.size() - 1]


func _wall_idle(scene: Node) -> bool:
    return scene.wall_tween == null or not scene.wall_tween.is_valid()


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    # Geometry helpers: the loop is closed and a half share is half the length.
    var rail := Rect2(Vector2(0, 0), Vector2(300, 200))
    var loop: PackedVector2Array = scene._rounded_loop(rail, 12.0)
    expect(loop.size() > 8 and loop[0].is_equal_approx(loop[loop.size() - 1]),
        "rounded rail is a closed loop")
    var total: float = 0.0
    for k in range(loop.size() - 1):
        total += loop[k].distance_to(loop[k + 1])
    var full: PackedVector2Array = scene._partial_path(loop, 1.0)
    var half: PackedVector2Array = scene._partial_path(loop, 0.5)
    var half_length: float = 0.0
    for k in range(half.size() - 1):
        half_length += half[k].distance_to(half[k + 1])
    expect(scene._partial_path(loop, 0.0).is_empty(), "a zero share draws nothing")
    expect(full.size() == loop.size(), "a full share keeps the whole loop")
    expect(absf(half_length - total * 0.5) < 0.01, "a half share is half the perimeter (%.2f of %.2f)" % [half_length, total])

    # Reduced motion: the wall closes at once, with no tween.
    scene.motion.reduced_motion = true
    scene.reduced_motion = true
    _fresh_board(scene, 0)
    expect(scene.wall_progress == 0.0 and _wall_idle(scene), "a new blank board has no wall")
    var answer: Array = Factory.reference_answer(0)
    var last: int = _fill_but_last(scene, 0)
    expect(scene.wall_progress == 0.0, "an unsolved board keeps the wall at 0 before the last square")
    scene._select(last)
    scene._enter(int(answer[last]))
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 1 is solved after the last entry")
    expect(scene.wall_progress == 1.0, "reduced motion closes the wall immediately (%.3f)" % scene.wall_progress)
    expect(_wall_idle(scene), "reduced motion starts no wall tween")

    scene.undo_button.pressed.emit()
    expect(scene.wall_progress == 0.0 and _wall_idle(scene), "Undo of the solving entry reopens the wall")
    scene._select(last)
    scene._enter(int(answer[last]))
    expect(scene.wall_progress == 1.0, "re-entering the last number closes the wall again")

    scene._restart()
    expect(scene.wall_progress == 0.0 and _wall_idle(scene), "Restart reopens the wall")

    _fresh_board(scene, 0)
    last = _fill_but_last(scene, 0)
    scene._select(last)
    scene._enter(int(answer[last]))
    expect(scene.wall_progress == 1.0, "board 1 solved again closes the wall")

    Progress.set_level(scene.state, 1)
    scene._load_level()
    expect(scene.wall_progress == 0.0 and _wall_idle(scene), "loading board 2 leaves no wall")

    # Animated: the wall starts open, runs on a tween and ends exactly closed.
    scene.motion.reduced_motion = false
    scene.reduced_motion = false
    _fresh_board(scene, 0)
    last = _fill_but_last(scene, 0)
    scene._select(last)
    scene._enter(int(answer[last]))
    expect(scene.wall_progress >= 0.0 and scene.wall_progress < 1.0,
        "the animated wall starts below 1.0 (%.3f)" % scene.wall_progress)
    expect(not _wall_idle(scene), "the animated wall runs a tween")
    await create_timer(1.3).timeout
    expect(scene.wall_progress == 1.0, "the animated wall ends exactly at 1.0 (%.6f)" % scene.wall_progress)
    expect(_wall_idle(scene), "the finished wall tween is no longer running")

    # Undo during the animation stops it and reopens the wall.
    _fresh_board(scene, 0)
    last = _fill_but_last(scene, 0)
    scene._select(last)
    scene._enter(int(answer[last]))
    scene.undo_button.pressed.emit()
    await create_timer(1.3).timeout
    expect(scene.wall_progress == 0.0, "Undo stops the wall animation and leaves it at 0 (%.3f)" % scene.wall_progress)

    # An unsolved board never shows any wall, however the entries change.
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261202
    _fresh_board(scene, 2)
    var open: Array = _open_cells(scene)
    var unsolved_checks := 0
    var leaked := 0
    for step in range(RANDOM_ENTRIES):
        var index: int = open[rng.randi_range(0, open.size() - 1)]
        if rng.randi_range(0, 4) == 0:
            scene.undo_button.pressed.emit()
        else:
            scene._select(index)
            scene._enter(rng.randi_range(0, 4))
        if not Rules.complete(scene.level, scene.state["entries"]):
            unsolved_checks += 1
            if scene.wall_progress != 0.0:
                leaked += 1
    expect(unsolved_checks > 0, "random entries left the board unsolved (%d times)" % unsolved_checks)
    expect(leaked == 0, "an unsolved board never shows the wall (%d leaks)" % leaked)

    scene.queue_free()
    await process_frame
    _clean()
    print("futoshiki-terrace terrace wall: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
