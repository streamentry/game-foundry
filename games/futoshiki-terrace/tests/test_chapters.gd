extends SceneTree
## Themed chapters (QA checklist L9): names, the chapter line on journey boards, hidden
## on today's board, and the chapter-complete line on the solve message.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Chapters = preload("res://scripts/chapters.gd")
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
    var names: Array = Chapters.NAMES
    expect(names.size() == ceili(float(count) / Chapters.SIZE), "one name per chapter of %d boards" % Chapters.SIZE)
    var seen: Dictionary = {}
    for name in names:
        expect(str(name) != "", "no empty chapter name")
        expect(str(name).length() <= 20, "chapter name fits 20 characters: %s" % name)
        expect(not seen.has(name), "chapter names are distinct: %s" % name)
        seen[name] = true
    expect(Chapters.line(1, count) == "Chapter 1 of 10 · Dawn Terrace", "line for board 1 (got \"%s\")" % Chapters.line(1, count))
    expect(Chapters.line(10, count) == "Chapter 1 of 10 · Dawn Terrace", "line for board 10 (got \"%s\")" % Chapters.line(10, count))
    expect(Chapters.line(11, count) == "Chapter 2 of 10 · Morning Orchard", "line for board 11 (got \"%s\")" % Chapters.line(11, count))
    expect(Chapters.line(count, count) == "Chapter 10 of 10 · Midnight Hearth", "line for the last board (got \"%s\")" % Chapters.line(count, count))
    for board in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(board, count), "board %d ends a chapter" % board)
    expect(Chapters.is_last_in_chapter(count, count), "the last board ends a chapter")
    expect(not Chapters.is_last_in_chapter(9, count) and not Chapters.is_last_in_chapter(11, count),
        "boards 9 and 11 do not end a chapter")

    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.visible, "the chapter line shows on a journey board")
    expect(scene.chapter_label.text == Chapters.line(int(scene.state["level"]) + 1, count),
        "the chapter line matches the journey board")
    expect(scene.chapter_label.get_theme_font_size("font_size") >= 16, "chapter line is at least 16 px")

    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.visible, "the chapter line is hidden while today's board is open")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible, "the chapter line returns with the journey")

    # Solving board 10 finishes chapter 1.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    expect(scene.chapter_label.text == Chapters.line(10, count), "board 10 shows its chapter")
    var answer: Array = Factory.reference_answer(9)
    var givens: Dictionary = Rules.givens(scene.level)
    for i in range(16):
        if not givens.has(i):
            scene._set_entry(i, int(answer[i]))
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 10 is solved")
    expect(scene.feedback.text.contains("Chapter complete: Dawn Terrace."),
        "the solve message names the finished chapter (got \"%s\")" % scene.feedback.text)

    scene.queue_free()
    await process_frame
    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
