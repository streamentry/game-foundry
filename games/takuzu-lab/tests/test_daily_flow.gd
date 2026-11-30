extends SceneTree
## Daily board and journey badges on the real scene (QA checklist P2, P3, P4).
## Takuzu Lab keeps its existing Daily 4×4 mode: it plays today's shared 4×4 board,
## records the solve for the forgiving streak, shows Daily.status_text, and never
## feeds the badges. A journey solve feeds the badge and next-goal line, once.
const Factory = preload("res://scripts/puzzle_factory.gd")
const Rules = preload("res://scripts/binary_rules.gd")
const Store = preload("res://scripts/progress_store.gd")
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
        push_error("daily flow watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


## Fills every editable cell with the reference solution through the game's move path.
func _solve_board(app: Node) -> void:
    var size: int = int(app.puzzle["size"])
    for r in range(size):
        for c in range(size):
            if app.puzzle["givens"][r][c] == -1:
                app._apply_move(r, c, int(app.puzzle["solution"][r][c]))


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var today: String = Daily.today()
    var daily_button: Button = scene.daily_button
    expect(daily_button != null, "the Today button exists")
    expect(daily_button.custom_minimum_size.y >= 44.0, "the daily button is at least 44 pt tall")
    expect(daily_button.accessibility_name == "Today", "the daily button has a screen-reader name")

    # First launch opens today's shared board, with the status line before any solve.
    expect(scene.mode == "daily" and scene.day == today, "first launch opens today's daily board")
    expect(int(scene.puzzle["seed"]) == int(Factory.for_day(today, 4)["seed"]), "the daily board is Factory.for_day(today, 4)")
    expect(scene.daily_label.text == Daily.status_text(today), "the daily label shows Daily.status_text")
    expect(scene.daily_label.text == "A new board is ready today.", "status before the daily solve (got \"%s\")" % scene.daily_label.text)
    expect(scene.chapter_label.text == "10 more boards to the First Ten badge.", "badge line shows the first goal before any solve (got \"%s\")" % scene.chapter_label.text)

    # Solve today's board through the game's move function.
    _solve_board(scene)
    expect(Rules.is_solved(scene.board), "the daily board is solved")
    expect(Daily.is_solved(today), "solving the daily board records it for today")
    expect(Daily.streak(today) == 1, "the first daily solve starts the streak")
    expect(scene.daily_label.text == "Today's board is solved.", "the label says Today's board is solved. (got \"%s\")" % scene.daily_label.text)
    expect(scene.status_label.text.begins_with("Complete."), "the normal solve message plays")
    expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")
    expect(scene.chapter_label.text == "10 more boards to the First Ten badge.", "a daily solve leaves the badge line unchanged")

    # Journey level 1: the badge and next-goal line update on the solve.
    scene._open_level(1)
    await process_frame
    expect(scene.mode == "level" and int(scene.puzzle["level"]) == 1, "journey level 1 opens")
    expect(scene.chapter_label.text.contains("10 more boards to the First Ten badge."), "journey level 1 starts with the first goal")
    _solve_board(scene)
    expect(Rules.is_solved(scene.board), "journey level 1 is solved")
    expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
    expect(scene.chapter_label.text.contains("9 more boards to the First Ten badge."),
        "the badge line shows the next goal (got \"%s\")" % scene.chapter_label.text)
    expect(scene.daily_label.text == "Today's board is solved.", "the daily label keeps today's solve")

    # Undo and re-solve the same journey board: it must not count twice.
    var row: int = -1
    var column: int = -1
    for r in range(int(scene.puzzle["size"])):
        for c in range(int(scene.puzzle["size"])):
            if scene.puzzle["givens"][r][c] == -1:
                row = r
                column = c
    scene.undo_button.pressed.emit()
    expect(not Rules.is_solved(scene.board), "undo reopens the solved journey board")
    scene._apply_move(row, column, int(scene.puzzle["solution"][row][column]))
    expect(Rules.is_solved(scene.board), "re-solving restores the solved board")
    expect(Milestones.solved_count() == 1, "re-solving a journey board does not count again")
    expect(scene.chapter_label.text.contains("9 more boards to the First Ten badge."), "badge line still shows the next goal after a re-solve")

    scene.queue_free()
    await process_frame
    _clean()
    print("Takuzu daily flow: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
