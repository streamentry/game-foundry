extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene. Each
## "relaunch" frees the scene and instantiates a new one.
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


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await process_frame


## The first two ship squares of the answer that are not already given.
func _open_ship_cells(index: int, count: int) -> Array:
    var blank: Array = Rules.blank(Factory.make(index))
    var picked: Array = []
    for cell in Rules.ship_cells(Factory.reference_solution(index)):
        if int(blank[int(cell)]) == 0 and picked.size() < count:
            picked.append(int(cell))
    return picked


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Open today's board and make two real moves through the game's move function.
    var first: Node = await _open_scene()
    var journey_before: Dictionary = first.state.duplicate(true)
    var journey_level: int = int(first.state["level"])
    first.daily_button.pressed.emit()
    expect(int(first.state["level"]) == today_index, "today's board opens on Daily.index_for(today)")
    var moves: Array = _open_ship_cells(today_index, 2)
    expect(moves.size() == 2, "today's board has two open ship squares to mark")
    for cell in moves:
        expect(first._set_entry(int(cell), 1), "a real move on today's board is accepted")
    var entries_after_moves: Array = first.state["entries"].duplicate(true)
    expect(DailyBoard.was_open(Daily.today()), "today's board is saved as open before the app closes")
    await _close_scene(first)

    # Relaunch: today's board opens again with the same entries and the journey is unchanged.
    var second: Node = await _open_scene()
    expect(not second.journey_state.is_empty(), "a relaunch reopens today's board")
    expect(int(second.state["level"]) == today_index, "the reopened board is today's board")
    expect(second.state["entries"] == entries_after_moves, "the reopened board has the same entries")
    expect(second.daily_button.text == "Back to my boards", "the reopened board reads Back to my boards")
    expect(second.journey_state == journey_before, "the journey copy is unchanged by the daily board")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged by the daily board")

    # Back to my boards: the journey opens on the next relaunch.
    second.daily_button.pressed.emit()
    expect(int(second.state["level"]) == journey_level, "Back to my boards returns to the journey")
    expect(second.journey_state.is_empty(), "returning clears the daily copy")
    await _close_scene(second)
    var third: Node = await _open_scene()
    expect(third.journey_state.is_empty(), "a relaunch after Back opens the journey")
    expect(int(third.state["level"]) == journey_level, "a relaunch after Back shows the journey board")
    expect(not DailyBoard.was_open(Daily.today()), "a relaunch after Back does not reopen today's board")

    # Today's board again: the same entries come back.
    third.daily_button.pressed.emit()
    expect(third.state["entries"] == entries_after_moves, "Today's board returns the same entries")
    await _close_scene(third)

    # A saved board for another date is never shown as today's.
    var other_entries: Array = []
    for i in range(Factory.make(3)["size"] * Factory.make(3)["size"]):
        other_entries.append(1 if i == 0 else 0)
    DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": 3,
        "unlocked": 1, "entries": other_entries})
    var fourth: Node = await _open_scene()
    expect(fourth.journey_state.is_empty(), "another date's open board does not reopen on launch")
    fourth.daily_button.pressed.emit()
    expect(int(fourth.state["level"]) == today_index, "Today's board ignores another date's save")
    expect(fourth.state["entries"] == Rules.blank(Factory.make(today_index)),
        "another date's entries are not used for today's board")
    await _close_scene(fourth)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
