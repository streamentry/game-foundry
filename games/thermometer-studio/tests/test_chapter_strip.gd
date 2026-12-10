extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const ChapterStrip = preload("res://scripts/chapter_strip.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _check_pure()
    await _check_scene()
    print("Chapter strip: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)

func _check_pure() -> void:
    var none: Array = ChapterStrip.solved_slots(0, 1, false, 100)
    expect(none.size() == 10 and not none.has(true), "no boards solved on a fresh chapter")
    var first: Array = ChapterStrip.solved_slots(0, 1, true, 100)
    expect(first[0] == true and first.slice(1).all(func(v): return v == false),
        "completing the current board marks only its slot")
    var mid: Array = ChapterStrip.solved_slots(14, 15, false, 100)
    expect(mid[0] and mid[1] and mid[2] and mid[3] and not mid[4],
        "boards 10 to 13 solved before board 15 is reached")
    expect(ChapterStrip.solved_slots(14, 40, false, 100).all(func(v): return v == true),
        "every board of an earlier-solved chapter is marked")
    expect(ChapterStrip.summary(14, 15, false, 100) == 4, "summary counts solved slots")
    expect(ChapterStrip.summary(14, 40, false, 100) == 10, "summary counts a full chapter")
    var clipped: Array = ChapterStrip.solved_slots(92, 100, false, 95)
    expect(clipped.slice(0, 5).all(func(v): return v == true) and clipped.slice(5).all(func(v): return v == false),
        "boards beyond the count are never marked solved")

func _check_scene() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for chapter strip checks")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.chapter_strip != null and app.chapter_strip.visible, "chapter strip exists and is visible")
    expect(app.chapter_strip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "chapter strip ignores the mouse")
    expect(app.chapter_strip.custom_minimum_size.y <= 32, "chapter strip is a slim row")
    expect(app.solved_label.text == "0 of 10 solved", "solved count starts at 0 of 10")
    var answer: Array = Factory.reference_solution(0)
    for i in range(answer.size()):
        if int(answer[i]) > 0:
            var tube: Array = app.level["tubes"][i]
            app._tap(int(tube[int(answer[i]) - 1]))
    expect(Rules.complete(app.level, app.state["entries"]), "real taps solve board 1")
    expect(app.solved_label.text == "1 of 10 solved", "solved count shows the solved board")
    expect(app.chapter_strip.solved[0] == true and app.chapter_strip.current == 0,
        "strip marks board 1 solved and current")
    app._next()
    await process_frame
    expect(app.chapter_strip.current == 1 and app.chapter_strip.solved[0] == true,
        "strip keeps board 1 solved after moving to board 2")
    app._enter_daily()
    await process_frame
    expect(not app.chapter_strip.visible and not app.solved_label.visible, "strip is hidden on Today's board")
    app._leave_daily()
    await process_frame
    expect(app.chapter_strip.visible, "strip returns with the journey")
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
