extends SceneTree
## Themed chapters (QA checklist L9): names, chapter lines and boundaries, plus the chapter
## label and the chapter-complete message on the real scene. Today's board shows no chapter.

const Chapters = preload("res://scripts/chapters.gd")
const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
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
        push_error("chapters watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    DailyBoard.clear_all()
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _button_named(scene: Node, text_value: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        var button := node as Button
        if button != null and button.text == text_value:
            return button
    return null


func _check_helpers() -> void:
    var count: int = Factory.COUNT
    var expected_chapters: int = ceili(float(count) / Chapters.SIZE)
    expect(Chapters.NAMES.size() == expected_chapters,
        "chapter names count %d equals ceil(COUNT/10) = %d" % [Chapters.NAMES.size(), expected_chapters])
    var seen: Dictionary = {}
    for chapter_name in Chapters.NAMES:
        expect(not str(chapter_name).is_empty(), "a chapter name is not empty")
        expect(str(chapter_name).length() <= 20, "chapter name fits 20 characters (%s)" % chapter_name)
        expect(not seen.has(chapter_name), "chapter name is unique (%s)" % chapter_name)
        seen[chapter_name] = true
    expect(Chapters.line(1, count) == "Chapter 1 of %d · Seed Packets" % expected_chapters,
        "line for board 1 (%s)" % Chapters.line(1, count))
    expect(Chapters.line(10, count) == "Chapter 1 of %d · Seed Packets" % expected_chapters,
        "line for board 10 (%s)" % Chapters.line(10, count))
    expect(Chapters.line(11, count) == "Chapter 2 of %d · First Shoots" % expected_chapters,
        "line for board 11 (%s)" % Chapters.line(11, count))
    expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [expected_chapters, expected_chapters, Chapters.NAMES[expected_chapters - 1]],
        "line for the last board (%s)" % Chapters.line(count, count))
    for level in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(level, count), "board %d ends a chapter" % level)
    expect(Chapters.is_last_in_chapter(count, count), "the final board ends a chapter")
    expect(not Chapters.is_last_in_chapter(9, count), "board 9 does not end a chapter")
    expect(not Chapters.is_last_in_chapter(11, count), "board 11 does not end a chapter")


func _run() -> void:
    _clean()
    _check_helpers()
    var count: int = Factory.COUNT

    # Journey board one shows its chapter line.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.text.begins_with(Chapters.line(1, count)),
        "journey board one shows its chapter line (%s)" % scene.chapter_label.text)
    expect(scene.chapter_label.visible, "the chapter label is visible on the journey")

    # A solve that does not end a chapter says nothing about chapters.
    scene.cards[int(scene.board["answer"])].pressed.emit()
    expect(not scene.status.text.contains("Chapter complete"),
        "no chapter message after a solve in the middle of a chapter")

    # Board ten ends chapter one: the solve message names it.
    Progress.set_round(scene.state, 9)
    scene._load_round()
    expect(scene.chapter_label.text.begins_with(Chapters.line(10, count)), "board ten shows its chapter line")
    scene.cards[int(scene.board["answer"])].pressed.emit()
    expect(scene.status.text.contains("Chapter complete: %s." % Chapters.name_of(10)),
        "solving board ten names the finished chapter (%s)" % scene.status.text)

    # Today's board shows no chapter line.
    _button_named(scene, "Today's board").pressed.emit()
    expect(scene.in_daily, "today's board is open")
    expect(not scene.chapter_label.visible and scene.chapter_label.text.is_empty(),
        "the chapter label is hidden on today's board")
    _button_named(scene, "Back to my boards").pressed.emit()
    expect(scene.chapter_label.visible and scene.chapter_label.text.begins_with(Chapters.line(10, count)),
        "the chapter label returns on the journey")

    scene.queue_free()
    await process_frame
    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
