extends SceneTree
## Today's board survives closing the app (G7): an open daily board with real moves comes back
## after a restart with the same entries; the journey save is untouched; Back to my boards opens
## the journey; Today's board again returns the same entries; a saved board for another date is ignored.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")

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
        push_error("daily resume watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Starts the real scene and lets it build and load.
func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await process_frame
    await process_frame


## Writes the correct digit into two open squares through the game's own select and entry path.
func _make_two_moves(scene: Node) -> void:
    var answer: Array = Factory.reference_solution(scene._board_index())
    var moves := 0
    var givens: Dictionary = Rules.givens(scene.level)
    for p in range(answer.size()):
        if moves == 2:
            break
        if int(scene._entries()[p]) == 0 and not givens.has(p):
            scene._select(p)
            scene._enter(int(answer[p]))
            moves += 1


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # First session: open today's board and make two real moves.
    var first: Node = await _open_scene()
    first.daily_button.pressed.emit()
    expect(first.daily_session, "today's board opens in the first session")
    _make_two_moves(first)
    var entries: Array = first._entries().duplicate()
    var filled: int = 0
    for value in entries:
        if int(value) > 0:
            filled += 1
    expect(filled >= 2, "two real moves were made on today's board")
    expect(DailyBoard.was_open(Daily.today()), "today's board is saved as open while it is on screen")
    var journey_before: Dictionary = Progress.load_saved()
    await _close_scene(first)

    # Restart: the app comes back on today's board with the same entries.
    var second: Node = await _open_scene()
    expect(second.daily_session, "a restart reopens today's board")
    expect(second._board_index() == today_index, "the reopened board is today's index")
    expect(second._entries() == entries, "the reopened board has the same entries")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged by today's board")
    expect(int(second.state["level"]) == int(journey_before["level"]), "the journey level is unchanged")

    # Back to my boards: the journey opens, and the daily board is no longer open.
    second.daily_button.pressed.emit()
    expect(not second.daily_session, "Back to my boards leaves today's board")
    expect(not DailyBoard.was_open(Daily.today()), "leaving saves today's board as closed")
    await _close_scene(second)

    var third: Node = await _open_scene()
    expect(not third.daily_session, "after leaving, a restart opens the journey")
    expect(int(third.state["level"]) == int(journey_before["level"]), "the restart opens the same journey board")

    # Today's board again: the same entries come back.
    third.daily_button.pressed.emit()
    expect(third.daily_session, "Today's board opens again")
    expect(third._entries() == entries, "Today's board again returns the same entries")
    await _close_scene(third)

    # A saved daily state for another date is ignored.
    var other_index: int = 3
    DailyBoard.save("2000-01-01", true, {"version": 1, "level": other_index, "unlocked": 1,
        "entries": Rules.blank(Factory.make(other_index))})
    var fourth: Node = await _open_scene()
    expect(not fourth.daily_session, "a board saved for another date does not reopen")
    fourth.daily_button.pressed.emit()
    expect(fourth.daily_session and fourth._board_index() == today_index,
        "Today's board ignores another date's saved board")
    expect(fourth._entries() == Rules.blank(Factory.make(today_index)),
        "another date's entries are not used for today")
    await _close_scene(fourth)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
