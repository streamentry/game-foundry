extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene: a
## half-finished daily board reopens with the same entries after a restart; the journey
## save is unchanged by it; Back to my boards leaves the daily board closed on restart;
## Today's board resumes the same entries when pressed again; a saved board for another
## date is ignored.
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


## JSON reads numbers back as floats; compare the cell values as ints.
func _ints(values: Array) -> Array:
    var out: Array = []
    for value in values:
        out.append(int(value))
    return out


## Brings up a fresh copy of the real scene and lets it settle.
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


## Draws two sides of the solution through the game's own tap path (select, then side).
func _make_two_moves(scene: Node, level_index: int) -> void:
    var made: int = 0
    for edge in Factory.reference_edges(level_index):
        if made == 2:
            break
        if int(scene.state["entries"][int(edge)]) == 0 and _tap_edge(scene, int(edge)):
            made += 1


## Draws one side through the game's tap path: select the square, then press the side.
func _tap_edge(scene: Node, edge: int) -> bool:
    for cell in range(Rules.cell_count(scene.level)):
        var sides: Array = Rules.cell_edges(scene.level, cell)
        for side in range(4):
            if int(sides[side]) == edge:
                scene._select_cell(cell)
                scene._toggle(side)
                return true
    return false


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Open today's board, make two moves, then close the app.
    var scene: Node = await _open_scene()
    expect(not DailyBoard.was_open(Daily.today()), "nothing is saved as open on a clean start")
    expect(not scene._in_daily(), "a clean start opens the journey")
    scene.daily_button.pressed.emit()
    expect(scene._in_daily(), "Today's board opens")
    expect(DailyBoard.was_open(Daily.today()), "entering today's board saves it as open")
    _make_two_moves(scene, today_index)
    var entries_before: Array = scene.state["entries"].duplicate(true)
    var moved: int = 0
    for value in entries_before:
        if int(value) != 0:
            moved += 1
    expect(moved >= 2, "two moves were made on today's board")
    expect(_ints(DailyBoard.state_for(Daily.today())["entries"]) == entries_before,
        "the moves are saved for today")
    var journey_after_moves: Dictionary = Progress.load_saved().duplicate(true)
    expect(int(journey_after_moves["level"]) == 0, "the journey save still points at journey board 1")
    await _close_scene(scene)

    # Restart: today's board reopens with the same entries.
    scene = await _open_scene()
    expect(scene._in_daily(), "a restart reopens today's board")
    expect(int(scene.state["level"]) == today_index, "the reopened board is today's index")
    expect(scene.state["entries"] == entries_before, "the reopened board has the same entries")
    expect(Progress.load_saved() == journey_after_moves, "the journey save is unchanged by the daily board")
    expect(int(scene.journey_state["level"]) == 0, "the journey level is remembered on reopen")
    expect(int(scene.state["unlocked"]) == int(scene.journey_state["unlocked"]),
        "the reopened daily board keeps the journey's unlocked count")

    # Back to my boards: the journey opens on the next restart.
    scene.daily_button.pressed.emit()
    expect(not scene._in_daily(), "Back to my boards returns to the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving saves today's board as closed")
    await _close_scene(scene)

    scene = await _open_scene()
    expect(not scene._in_daily(), "a restart after Back to my boards opens the journey")
    expect(int(scene.state["level"]) == 0, "the journey opens on journey board 1")

    # Today's board again: the same entries come back.
    scene.daily_button.pressed.emit()
    expect(scene._in_daily(), "Today's board opens again")
    expect(scene.state["entries"] == entries_before, "Today's board resumes the same entries")
    await _close_scene(scene)

    # A saved board for another date is ignored.
    var other_entries: Array = Rules.blank(Factory.make(today_index))
    for p in range(2):
        other_entries[int(Factory.reference_edges(today_index)[p])] = 1
    var other_state: Dictionary = {"version": 1, "level": today_index, "unlocked": 1,
        "entries": other_entries}
    expect(DailyBoard.save("2000-01-01", true, other_state), "a board for another date can be written")
    expect(DailyBoard.state_for(Daily.today()).is_empty(), "a board saved for another date is not today's")
    expect(not DailyBoard.was_open(Daily.today()), "a board saved for another date does not reopen today")
    scene = await _open_scene()
    expect(not scene._in_daily(), "another date's board does not reopen on start")
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == Rules.blank(Factory.make(today_index)),
        "today's board starts fresh when only another date was saved")
    await _close_scene(scene)

    DailyBoard.clear_all()
    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
