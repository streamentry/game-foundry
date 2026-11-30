extends SceneTree
## Themed chapters (QA checklist L9): names, chapter lines and chapter ends in the
## helper, and the chapter label on the real scene (journey only, hidden on today's board).
const Factory = preload("res://scripts/level_factory.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
        push_error("chapters watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var count: int = Factory.COUNT
    var names: Array = Chapters.NAMES
    expect(names.size() == int(ceil(float(count) / Chapters.SIZE)),
        "chapter names count is ceil(COUNT / 10) (got %d)" % names.size())
    var seen := {}
    for name in names:
        expect(str(name) != "", "chapter name is not empty")
        expect(str(name).length() <= 20, "chapter name fits 20 characters: %s" % name)
        expect(not seen.has(str(name).to_lower()), "chapter name is distinct: %s" % name)
        seen[str(name).to_lower()] = true

    expect(Chapters.line(1, count) == "Chapter 1 of 18 · Pine Shavings", "line for board 1")
    expect(Chapters.line(10, count) == "Chapter 1 of 18 · Pine Shavings", "line for board 10")
    expect(Chapters.line(11, count) == "Chapter 2 of 18 · Oak Bench", "line for board 11")
    expect(Chapters.line(count, count) == "Chapter 18 of 18 · Finished Chest", "line for the last board")

    for board in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(board, count), "board %d ends a chapter" % board)
    expect(Chapters.is_last_in_chapter(count, count), "the last board ends a chapter")
    for board in [1, 9, 11, 19, count - 1]:
        expect(not Chapters.is_last_in_chapter(board, count), "board %d does not end a chapter" % board)

    await _check_scene()


func _check_scene() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var board: int = int(scene.state["level"]) + 1
    var line: String = Chapters.line(board, Factory.COUNT)
    expect(scene.chapter_label.visible and scene.chapter_label.text.begins_with(line),
        "the journey board shows its chapter line (got \"%s\")" % scene.chapter_label.text)

    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.text.contains("Chapter "),
        "the chapter line is hidden on today's board")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible and scene.chapter_label.text.begins_with(line),
        "the chapter line returns after Back to my boards")

    scene.queue_free()
    await process_frame
    Daily.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
