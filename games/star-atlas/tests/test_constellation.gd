extends SceneTree
## Star Atlas constellation: the chain order is pure and deterministic on all 100 boards,
## and the real scene shows the constellation only while its board is solved.
const Factory = preload("res://scripts/level_factory.gd")
const Constellation = preload("res://scripts/constellation.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
var count: int = 0
var errors: int = 0


func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("constellation test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    Coach.clear()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _check_chain_pure() -> void:
    for i in range(Factory.COUNT):
        var stars: Array = Factory.reference_stars(i)
        var n: int = int(Factory.make(i)["size"])
        var first: Array = Constellation.chain(stars, n)
        var second: Array = Constellation.chain(stars, n)
        expect(first == second, "chain is identical on repeat for board %d" % i)
        var sorted_first: Array = first.duplicate()
        sorted_first.sort()
        var sorted_stars: Array = stars.duplicate()
        sorted_stars.sort()
        expect(sorted_first == sorted_stars, "chain visits every star exactly once on board %d" % i)
        expect(first.size() == stars.size(), "chain length matches star count on board %d" % i)
        expect(int(first[0]) == int(sorted_stars[0]), "chain starts at the smallest index on board %d" % i)


func _place_all(scene, stars: Array) -> void:
    for id in stars:
        scene._set_entry(int(id), 1)


func _run() -> void:
    _clean()
    _check_chain_pure()

    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    var scene = packed.instantiate()
    root.add_child(scene)
    await process_frame
    scene.motion.reduced_motion = true
    var stars: Array = Factory.reference_stars(0)
    var n: int = int(Factory.make(0)["size"])
    var constellation = scene.constellation

    expect(not constellation.is_shown(), "no constellation before any star is placed")
    _place_all(scene, stars.slice(0, stars.size() - 1))
    await process_frame
    expect(not constellation.is_shown(), "no constellation while the board is unsolved")

    scene._set_entry(int(stars[stars.size() - 1]), 1)
    await process_frame
    await process_frame
    expect(constellation.is_shown(), "constellation shows when the board is solved")
    expect(constellation.points.size() == n, "constellation has one point per star")
    expect(is_equal_approx(constellation.drawn, float(n - 1)), "reduced motion draws every segment at once")

    scene._undo()
    await process_frame
    expect(not constellation.is_shown(), "undo hides the constellation")

    scene._set_entry(int(stars[stars.size() - 1]), 1)
    await process_frame
    expect(constellation.is_shown(), "solving again shows the constellation again")

    scene._restart()
    await process_frame
    expect(not constellation.is_shown(), "restart hides the constellation")

    # Animated path: the segments draw in over time, starting from nothing.
    scene.motion.reduced_motion = false
    _place_all(scene, stars)
    await process_frame
    expect(constellation.is_shown(), "animated solve shows the constellation")
    expect(constellation.drawn < float(n - 1), "animated solve starts before the last segment")
    await create_timer((n - 1) * Constellation.SEGMENT_SECONDS + 0.3).timeout
    expect(is_equal_approx(constellation.drawn, float(n - 1)), "animated constellation reaches every segment")

    scene.queue_free()
    await process_frame
    _clean()
    print("CONSTELLATION: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
