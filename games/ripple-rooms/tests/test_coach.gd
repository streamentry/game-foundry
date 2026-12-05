extends SceneTree
const Coach = preload("res://scripts/coach.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const SETTINGS_PATH: String = "user://settings.json"
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

func _clean() -> void:
    DailyBoard.clear_all()
    for path in [Progress.FILE_PATH, SETTINGS_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _write_settings(data: Dictionary) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    file.store_string(JSON.stringify(data))
    file.close()

func _read_settings() -> Dictionary:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return {}
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK:
        return {}
    return parser.data if typeof(parser.data) == TYPE_DICTIONARY else {}

func _room_of(app, index: int) -> int:
    for i in range(app.level["rooms"].size()):
        if app.level["rooms"][i].has(index):
            return i
    return -1

func _shows_coach(app) -> bool:
    for step in [0, 1, 2]:
        if app.info_label.text.contains(Coach.text(step)):
            return true
    return false

func _pure() -> void:
    expect(Coach.advance(0, "select") == 1, "select moves step 0 to 1")
    expect(Coach.advance(1, "place") == 2, "place moves step 1 to 2")
    expect(Coach.advance(0, "place") == 2, "place from step 0 moves to 2")
    expect(Coach.advance(2, "room") == 3, "a room moves step 2 to done")
    expect(Coach.advance(0, "room") == 3, "a room moves step 0 to done")
    expect(Coach.advance(1, "select") == 1, "select does not move step 1 back")
    expect(Coach.advance(3, "select") == 3, "done stays done")
    expect(Coach.advance(2, "tap") == 2, "unknown event changes nothing")
    expect(Coach.text(3) == "", "done step has no text")
    expect(Coach.text(-1) == Coach.text(0), "negative step clamps to step 0")
    expect(Coach.text(9) == "", "step above done clamps to done")
    var rng := RandomNumberGenerator.new()
    rng.seed = 1806
    var events: Array = ["select", "place", "room", "tap", "erase"]
    var never_back: bool = true
    for run in range(200):
        var step: int = 0
        for i in range(30):
            var next_step: int = Coach.advance(step, events[rng.randi() % events.size()])
            if next_step < step:
                never_back = false
            step = next_step
    expect(never_back, "coach step never decreases over seeded random sequences")

func _run() -> void:
    _pure()
    _clean()
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    app.motion.reduced_motion = true
    await process_frame
    expect(app.coach_step == 0, "a fresh install starts the coach")
    expect(app.info_label.text.begins_with("Tap an empty square."), "step 0 text is shown first")

    var original: Array = Rules.blank(app.level)
    var answer: Array = Factory.reference_solution(0)
    var target: int = -1
    for p in range(original.size()):
        if int(original[p]) == 0:
            target = p
            break
    expect(target >= 0, "editable cell exists")
    app._tap(target)
    expect(app.coach_step == 1, "tapping an editable square advances the coach")
    expect(app.info_label.text.begins_with("Now tap a number below."), "step 1 text is shown")

    app._enter(int(answer[target]))
    var room: int = _room_of(app, target)
    if app._completed_rooms(app._entries()).has(room):
        expect(app.coach_step == 3, "completing the room finishes the coach")
    else:
        expect(app.coach_step == 2, "placing a number reaches step 2")
        expect(app.info_label.text.begins_with("Fill every square of one room"), "step 2 text is shown")

    for p in app.level["rooms"][room]:
        var index: int = int(p)
        if int(original[index]) == 0:
            app._tap(index)
            app._enter(int(answer[index]))
    expect(app.coach_step == 3, "a finished room ends the coach")
    expect(not _shows_coach(app), "no coach text after the coach is done")
    expect(app.info_label.text.contains("room"), "original selected-square text is kept")
    var saved: Dictionary = _read_settings()
    expect(saved.get("coach_done", false) == true, "settings.json records coach_done true")

    app.queue_free()
    await process_frame
    var again = scene.instantiate()
    root.add_child(again)
    await process_frame
    expect(again.coach_step == 3, "a finished coach stays finished after restart")
    expect(not _shows_coach(again), "no coach text after restart")
    again.queue_free()
    await process_frame

    _write_settings({"reduced_motion": true})
    var legacy = scene.instantiate()
    root.add_child(legacy)
    await process_frame
    expect(legacy.reduced_motion == true, "settings with only reduced_motion still load it")
    legacy.queue_free()
    await process_frame

    _clean()
    print("Coach: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
