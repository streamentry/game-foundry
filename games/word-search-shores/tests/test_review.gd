extends SceneTree
## When the store may be asked to show its rating prompt: after solved boards on three days,
## once a release, and only over a solved board with nothing on top. Journey and daily boards
## both count, once each; an Undo never counts a board again.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")
const GATE := "user://foundry_review_gate.json"
var checks: int = 0
var failures: int = 0
var asked: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("review watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for path in [Progress.FILE_PATH, "user://settings.json", GATE, GATE + ".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _open() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


## The game's own review state, with the store's call replaced by a count.
func _count_requests(scene: Node) -> void:
    scene.review = Bridge.new(GATE, func() -> bool:
        asked += 1
        return true)
    scene.review.load_state()


func _find(scene: Node, word: int) -> void:
    var ends: Array = scene.word_ends[word]
    scene._tap(int(ends[0]))
    scene._tap(int(ends[1]))


func _solve(scene: Node) -> void:
    for word in range(scene.level["words"].size()):
        _find(scene, word)
    expect(Rules.complete(scene.level, scene.state["entries"]), "the board is solved")


func _run() -> void:
    _clean()
    var scene: Node = await _open()
    _count_requests(scene)
    var today: int = Bridge.local_day_ordinal()
    scene.review.record_completion(1, today - 2)
    scene.review.record_completion(2, today - 1)

    _find(scene, 0)
    _find(scene, 1)
    scene._ask_for_review()
    expect(asked == 0, "no request while the board is unfinished")
    expect(scene._review_rest.is_stopped(), "no pause runs over an open board")
    _find(scene, 2)
    expect(scene.review.completions() == 3, "one solved board is one more completion (%d)" % scene.review.completions())
    expect(not scene._review_rest.is_stopped(), "a solved board starts the pause")

    var key := InputEventKey.new()
    key.keycode = KEY_SHIFT
    key.pressed = true
    root.push_input(key)
    expect(scene._review_rest.is_stopped(), "a key or tap puts the request off")

    scene.open_help()
    scene._ask_for_review()
    expect(asked == 0, "no request over the help sheet")
    scene.help_sheet().close()

    # A request is still waiting here: an unfinished board must not get it.
    scene._undo()
    scene._ask_for_review()
    expect(asked == 0, "no request once the solve is undone")
    _find(scene, 2)
    expect(scene.review.completions() == 3, "Undo and the same word again is not a second completion (%d)" % scene.review.completions())
    expect(scene._review_rest.is_stopped(), "and starts no new pause")

    scene._review_rest.timeout.emit()
    expect(asked == 1, "one request when the pause ends over a solved board (%d)" % asked)

    scene._next()
    scene._ask_for_review()
    expect(int(scene.state["level"]) == 1 and asked == 1, "no request over the next, open board")
    _solve(scene)
    expect(scene.review.completions() == 4, "the next board counts (%d)" % scene.review.completions())
    scene._review_rest.timeout.emit()
    expect(asked == 1, "never a second request in this version (%d)" % asked)

    # Today's board counts too, and leaving and reopening it after an Undo adds nothing.
    scene._toggle_daily()
    _solve(scene)
    expect(scene.review.completions() == 5, "today's board counts (%d)" % scene.review.completions())
    scene._undo()
    scene._toggle_daily()
    scene._toggle_daily()
    _find(scene, 2)
    expect(Rules.complete(scene.level, scene.state["entries"]), "today's board is solved again")
    expect(scene.review.completions() == 5, "today's board is counted once (%d)" % scene.review.completions())
    scene._restart()
    _solve(scene)
    expect(scene.review.completions() == 6, "a restarted board played through is a new round (%d)" % scene.review.completions())

    # Close the app on the solved board and open it again.
    scene.queue_free()
    await process_frame
    var again: Node = await _open()
    expect(Rules.complete(again.level, again.state["entries"]), "the solved board reopens")
    expect(again.review.completions() == 6, "the game loads the count at start and reopening adds none (%d)" % again.review.completions())
    again.queue_free()
    await process_frame

    _clean()
    print("Word Search Shores review: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
