extends SceneTree
## Chapter start and Latest board buttons (journey navigation shortcuts) on the real
## scene: the pure target helpers, the jumps themselves, their disabled states, daily
## mode, and the touch target and text size of both buttons.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("journey jumps watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _check_targets() -> void:
    expect(Main.chapter_target(0) == 0, "chapter_target(0) is 0")
    expect(Main.chapter_target(3) == 0, "chapter_target(3) is 0")
    expect(Main.chapter_target(10) == 0, "chapter_target(10) is 0")
    expect(Main.chapter_target(15) == 10, "chapter_target(15) is 10")
    expect(Main.chapter_target(20) == 10, "chapter_target(20) is 10")
    expect(Main.chapter_target(99) == 90, "chapter_target(99) is 90")
    expect(Main.latest_target(1) == 0, "latest_target(1) is 0")
    expect(Main.latest_target(40) == 39, "latest_target(40) is 39")
    expect(Main.latest_target(500) == Factory.COUNT - 1, "latest_target(500) clamps to the last board")


func _run() -> void:
    _clean()
    _check_targets()

    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var chapter_button: Button = scene.chapter_button
    var latest_button: Button = scene.latest_button
    expect(chapter_button != null and latest_button != null, "both jump buttons exist")
    expect(chapter_button.custom_minimum_size.y >= 44.0, "Chapter start is at least 44 pt tall")
    expect(latest_button.custom_minimum_size.y >= 44.0, "Latest board is at least 44 pt tall")
    expect(chapter_button.get_theme_font_size("font_size") >= 16, "Chapter start text is at least 16 px")
    expect(latest_button.get_theme_font_size("font_size") >= 16, "Latest board text is at least 16 px")

    # Board 3 of a journey with 40 unlocked boards.
    scene.state["unlocked"] = 40
    Progress.set_level(scene.state, 2)
    scene._load_level()
    expect(not latest_button.disabled, "Latest board is enabled from board 3")
    expect(not chapter_button.disabled, "Chapter start is enabled from board 3")

    latest_button.pressed.emit()
    expect(int(scene.state["level"]) == 39, "Latest board jumps to board 40 (got %d)" % int(scene.state["level"]))
    expect(latest_button.disabled, "Latest board is disabled on the newest board")

    chapter_button.pressed.emit()
    expect(int(scene.state["level"]) == 30, "Chapter start from board 40 goes to board 31 (got %d)" % int(scene.state["level"]))
    chapter_button.pressed.emit()
    expect(int(scene.state["level"]) == 20, "Chapter start again goes to board 21 (got %d)" % int(scene.state["level"]))
    expect(int(Progress.load_saved()["level"]) == 20, "a jump is saved to the journey file")

    Progress.set_level(scene.state, 0)
    scene._load_level()
    scene._refresh()
    expect(chapter_button.disabled, "Chapter start is disabled on board 1")
    expect(not latest_button.disabled, "Latest board is enabled on board 1 with 40 unlocked")

    Progress.set_level(scene.state, 39)
    scene._load_level()
    scene._refresh()
    expect(latest_button.disabled, "Latest board is disabled at board 40")
    expect(not chapter_button.disabled, "Chapter start is enabled at board 40")

    # Today's board: both buttons are paused and the journey does not move.
    var saved_level: int = int(Progress.load_saved()["level"])
    scene._toggle_daily()
    expect(chapter_button.disabled and latest_button.disabled, "both jump buttons are disabled in today's board")
    var journey_level: int = int(scene.journey_state.get("level", -1))
    chapter_button.pressed.emit()
    latest_button.pressed.emit()
    expect(int(scene.journey_state.get("level", -2)) == journey_level, "jump presses leave the journey unchanged in today's board")
    expect(int(Progress.load_saved()["level"]) == saved_level, "the saved journey is unchanged in today's board")
    scene._toggle_daily()
    expect(scene.journey_state.is_empty(), "returning from today's board clears the journey copy")

    scene.queue_free()
    await process_frame
    _clean()
    print("futoshiki-terrace journey jumps: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
