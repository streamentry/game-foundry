extends SceneTree
## Themed chapters (L9): names, the chapter line and the last-puzzle rule, and the label on the real scene.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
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
        push_error("chapters watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    var count: int = Factory.COUNT
    var chapter_count: int = ceili(float(count) / float(Chapters.SIZE))

    # Names.
    expect(Chapters.NAMES.size() == chapter_count, "one name per chapter (%d)" % chapter_count)
    var seen: Dictionary = {}
    var distinct: bool = true
    var short_enough: bool = true
    var none_empty: bool = true
    for name in Chapters.NAMES:
        var text: String = str(name)
        if seen.has(text):
            distinct = false
        seen[text] = true
        if text.length() > 20:
            short_enough = false
        if text.strip_edges() == "":
            none_empty = false
    expect(distinct, "chapter names are distinct")
    expect(short_enough, "chapter names are at most 20 characters")
    expect(none_empty, "no chapter name is empty")

    # The chapter line.
    expect(Chapters.line(1, count) == "Chapter 1 of %d · %s" % [chapter_count, Chapters.NAMES[0]],
        "line for puzzle 1 (got \"%s\")" % Chapters.line(1, count))
    expect(Chapters.line(10, count) == "Chapter 1 of %d · %s" % [chapter_count, Chapters.NAMES[0]],
        "line for puzzle 10 stays in chapter 1")
    expect(Chapters.line(11, count) == "Chapter 2 of %d · %s" % [chapter_count, Chapters.NAMES[1]],
        "line for puzzle 11 starts chapter 2 (got \"%s\")" % Chapters.line(11, count))
    expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [chapter_count, chapter_count, Chapters.NAMES[chapter_count - 1]],
        "line for the last puzzle (got \"%s\")" % Chapters.line(count, count))

    # Last puzzle of each chapter.
    var last_ok: bool = true
    for board in range(10, count + 1, 10):
        if not Chapters.is_last_in_chapter(board, count):
            last_ok = false
    expect(last_ok, "puzzles 10, 20, … are the last of their chapter")
    expect(Chapters.is_last_in_chapter(count, count), "the final puzzle closes its chapter")
    expect(not Chapters.is_last_in_chapter(1, count) and not Chapters.is_last_in_chapter(11, count),
        "puzzles 1 and 11 do not close a chapter")

    # The real scene: the journey puzzle shows the line, today's board hides it.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.text.begins_with(Chapters.line(int(scene.state["level"]) + 1, count)),
        "the journey puzzle shows its chapter line (got \"%s\")" % scene.chapter_label.text)
    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.text.contains("Chapter"), "today's board hides the chapter line")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.text.begins_with(Chapters.line(int(scene.state["level"]) + 1, count)),
        "the chapter line returns with the journey")

    scene.queue_free()
    await process_frame
    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
