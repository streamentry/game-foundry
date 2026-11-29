extends SceneTree
## Themed chapters (QA checklist L9): names, chapter lines and chapter ends in the
## helper, and the chapter label on the real scene (level boards only, hidden on today's
## board and free play).
const Factory = preload("res://scripts/puzzle_factory.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Store = preload("res://scripts/progress_store.gd")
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

    expect(Chapters.line(1, count) == "Chapter 1 of 12 · First Morning", "line for level 1")
    expect(Chapters.line(10, count) == "Chapter 1 of 12 · First Morning", "line for level 10")
    expect(Chapters.line(11, count) == "Chapter 2 of 12 · Cool Slate", "line for level 11")
    expect(Chapters.line(count, count) == "Chapter 12 of 12 · Quiet Dawn", "line for the last level")

    for level in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(level, count), "level %d ends a chapter" % level)
    expect(Chapters.is_last_in_chapter(count, count), "the last level ends a chapter")
    for level in [1, 9, 11, 19, count - 1]:
        expect(not Chapters.is_last_in_chapter(level, count), "level %d does not end a chapter" % level)

    await _check_scene()


func _check_scene() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.mode == "daily", "first launch opens today's board")
    expect(not scene.chapter_label.visible and scene.chapter_label.text == "",
        "the chapter line is hidden on today's board")

    scene._open_level(11)
    var line: String = Chapters.line(11, Factory.COUNT)
    expect(scene.chapter_label.visible and scene.chapter_label.text == line,
        "the level board shows its chapter line (got \"%s\")" % scene.chapter_label.text)

    scene._open_daily()
    expect(not scene.chapter_label.visible and scene.chapter_label.text == "",
        "the chapter line is hidden again on today's board")

    scene.queue_free()
    await process_frame
    Daily.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
