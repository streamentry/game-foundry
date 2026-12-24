extends SceneTree
## Aim undo and Retry on the real scene (QA checklist G4). Quiet Shot has no Undo
## button: the aim is undone by pressing the opposite aim step. 1,000 random aim
## presses, each followed by the opposite press, must restore the exact aim, board
## screen and saved progress. Retry after a shot returns every board to its pre-shot
## screen with the same aim; the attempt count stays, since a shot was fired.
const Factory = preload("res://scripts/board_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const MOVES := 1000
const MOVES_PER_START := 25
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
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything an aim press can change: saved progress, the aim, the board screen and text.
func _snapshot(scene: Node) -> String:
    var saved: String = FileAccess.get_file_as_string(Progress.FILE_PATH) if FileAccess.file_exists(Progress.FILE_PATH) else ""
    return JSON.stringify({
        "state": scene.state,
        "journey": scene.journey_state,
        "result_size": scene.result.size(),
        "board_angle": scene.board.angle,
        "board_shot": scene.board.shot.size(),
        "aim_label": scene.aim_label.text,
        "status": scene.status.text,
        "detail": scene.detail.text,
        "saved": saved,
    })


func _button_for(buttons: Array, step: float) -> Button:
    for button in buttons:
        if is_equal_approx(float(button.get_meta("aim_step")), step):
            return button
    return null


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var buttons: Array = scene.aim_buttons
    expect(buttons.size() == 4, "four aim step buttons (found %d)" % buttons.size())

    # 1,000 random aim presses, each undone by the opposite press.
    var trials := 0
    var changed := 0
    var mismatches := 0
    var skipped := 0
    while trials < MOVES:
        if trials % MOVES_PER_START == 0:
            var board: int = rng.randi_range(0, Factory.COUNT - 1)
            Progress.set_level(scene.state, board)
            scene._load_level()
            scene._set_angle(rng.randf_range(-80.0, -15.0))
        var button: Button = buttons[rng.randi_range(0, buttons.size() - 1)]
        var step: float = float(button.get_meta("aim_step"))
        var target: float = float(scene.state["angle"]) + step
        if target < -85.0 or target > -10.0:
            skipped += 1
            continue
        var before: String = _snapshot(scene)
        button.pressed.emit()
        if _snapshot(scene) != before:
            changed += 1
        _button_for(buttons, -step).pressed.emit()
        if _snapshot(scene) != before:
            mismatches += 1
            if mismatches <= 5:
                push_error("FAIL: opposite press did not restore the aim after step %+.0f at %.1f" % [step, target - step])
        trials += 1
        if trials % 10 == 0:
            await process_frame
    expect(changed == MOVES, "every aim press changes the aim and screen (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "1,000 aim presses are each undone exactly (%d mismatches)" % mismatches)
    print("aim presses: %d trials, %d changed, %d mismatches, %d skipped at the aim limit"
        % [trials, changed, mismatches, skipped])

    # Retry: fire at a random aim on every board; Retry returns to the pre-shot screen.
    var retry_failures := 0
    for board in range(Factory.COUNT):
        _clean_progress_only()
        Progress.set_level(scene.state, board)
        scene._load_level()
        scene._set_angle(rng.randf_range(-80.0, -15.0))
        var aim: float = float(scene.state["angle"])
        var status_before: String = scene.status.text
        var detail_before: String = scene.detail.text
        var attempts_before: int = int(scene.state["attempts"])
        var name_before: String = str(scene.current["name"])
        scene.motion.reduced_motion = true  # the shot lands at once
        scene.fire_button.pressed.emit()
        if scene.result.is_empty():
            retry_failures += 1
            continue
        scene.again_button.pressed.emit()
        var ok: bool = scene.result.is_empty() and scene.board.shot.is_empty() \
            and is_equal_approx(float(scene.state["angle"]), aim) \
            and str(scene.current["name"]) == name_before \
            and scene.status.text == status_before and scene.detail.text == detail_before \
            and int(scene.state["attempts"]) == attempts_before + 1 \
            and not scene.fire_button.disabled and scene.again_button.disabled
        if not ok:
            retry_failures += 1
            if retry_failures <= 5:
                push_error("FAIL: Retry did not restore board %d (aim %.1f)" % [board + 1, aim])
    expect(retry_failures == 0, "Retry restores the pre-shot screen on all %d boards (%d failed)"
        % [Factory.COUNT, retry_failures])

    scene.queue_free()
    await process_frame
    _clean()
    print("Quiet Shot undo and retry: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Each Retry board starts from a clean journey save; the shared trackers stay as they are.
func _clean_progress_only() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
