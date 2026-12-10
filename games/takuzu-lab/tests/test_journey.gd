extends SceneTree
## Journey helpers (first unsolved level, read-only milestones file) and the
## "Continue journey" behaviour of the scene in daily and level modes.

const Journey = preload("res://scripts/journey.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/binary_rules.gd")

const SAVE_PATH: String = "user://takuzu_progress_v1.json"
const TEMP_PATH: String = "user://journey_test.json"

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _write_text(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _clear_state() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
    Milestones.clear_all()
    DailyBoard.clear_all()
    HintLog.clear_all()


func _run() -> void:
    # Pure: first unsolved level.
    _expect(Journey.first_unsolved([], 120) == 1, "nothing solved starts at board 1")
    _expect(Journey.first_unsolved([1, 2, 3], 120) == 4, "first gap after 1..3 is 4")
    _expect(Journey.first_unsolved(["1", "2"], 120) == 3, "numeric strings count as solved")
    _expect(Journey.first_unsolved([2, 3], 120) == 1, "a gap at 1 is found first")
    var every: Array = []
    for i in range(1, 121):
        every.append(i)
    _expect(Journey.first_unsolved(every, 120) == 1, "every board solved falls back to 1")
    _expect(Journey.first_unsolved([0, 999, "x", 1], 120) == 2, "junk entries are ignored")
    _expect(Journey.first_unsolved([], 0) == 1, "non-positive count clamps to 1")

    # Read-only file helpers.
    _expect(Journey.solved_levels("user://journey_missing_file.json") == [], "missing file gives no solved levels")
    _write_text(TEMP_PATH, JSON.stringify({"solved": ["3", "1", "abc"]}))
    _expect(Journey.solved_levels(TEMP_PATH) == [1, 3], "numeric keys come back sorted as ints")
    _write_text(TEMP_PATH, "not json")
    _expect(Journey.solved_levels(TEMP_PATH) == [], "bad JSON gives no solved levels")
    if FileAccess.file_exists(TEMP_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))

    # Scene: daily mode continues the journey at the first unsolved board.
    _clear_state()
    Milestones.record("1", 120)
    Milestones.record("2", 120)
    var scene: PackedScene = load("res://scenes/main.tscn")
    _expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app: Control = scene.instantiate()
    root.add_child(app)
    await process_frame

    _expect(app.mode == "daily", "app starts in daily mode")
    _expect(app.level_next.text.contains("Continue journey"), "daily mode offers Continue journey")
    _expect(app.level_next.disabled == false, "Continue journey is enabled in daily mode")

    app._step_level(1)
    await process_frame
    _expect(app.mode == "level", "Continue journey opens a journey board")
    _expect(int(app.puzzle["level"]) == 3, "Continue journey opens the first unsolved board (3)")
    _expect(app.level_next.text.contains("Next level"), "level mode shows Next level")
    _expect(app.next_is_primary == false, "Next level is secondary while the board is unsolved")

    # Solve board 3 through the real move path.
    var size: int = int(app.puzzle["size"])
    for r in range(size):
        for c in range(size):
            if app.puzzle["givens"][r][c] == -1 and app.board[r][c] == -1:
                app._apply_move(r, c, int(app.puzzle["solution"][r][c]))
    _expect(Rules.is_solved(app.board), "board 3 is solved through moves")
    _expect(app.next_is_primary == true, "Next level becomes primary after a journey solve")

    app._step_level(1)
    await process_frame
    _expect(int(app.puzzle["level"]) == 4, "Next level moves on to board 4")
    _expect(app.next_is_primary == false, "Next level is secondary again on an unsolved board")

    _clear_state()
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(TEMP_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))

    print("journey checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
