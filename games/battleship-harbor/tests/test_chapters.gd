extends SceneTree
## Themed chapters (QA checklist L9): the names, the chapter line, the chapter-complete
## note on the real scene, and the label hidden on today's board.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MAX_NAME_LENGTH: int = 20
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


func _check_names() -> void:
    var chapter_total: int = ceili(Factory.COUNT / float(Chapters.SIZE))
    expect(Chapters.NAMES.size() == chapter_total, "one name per chapter (%d)" % chapter_total)
    var seen: Dictionary = {}
    for name in Chapters.NAMES:
        expect(name != "", "no empty chapter name")
        expect(name.length() <= MAX_NAME_LENGTH, "'%s' is at most %d characters" % [name, MAX_NAME_LENGTH])
        expect(name.split(" ").size() <= 3, "'%s' has at most three words" % name)
        expect(not seen.has(name), "'%s' is distinct" % name)
        seen[name] = true


func _check_lines() -> void:
    var count: int = Factory.COUNT
    var total: int = Chapters.chapter_count(count)
    expect(Chapters.line(0, count) == "Chapter 1 of %d · %s" % [total, Chapters.NAMES[0]],
        "board 1 is in chapter 1 (got \"%s\")" % Chapters.line(0, count))
    expect(Chapters.line(9, count) == "Chapter 1 of %d · %s" % [total, Chapters.NAMES[0]],
        "board 10 is still in chapter 1 (got \"%s\")" % Chapters.line(9, count))
    expect(Chapters.line(10, count) == "Chapter 2 of %d · %s" % [total, Chapters.NAMES[1]],
        "board 11 starts chapter 2 (got \"%s\")" % Chapters.line(10, count))
    expect(Chapters.line(count - 1, count) == "Chapter %d of %d · %s" % [total, total, Chapters.NAMES[total - 1]],
        "the final board is in the last chapter (got \"%s\")" % Chapters.line(count - 1, count))


func _check_last_in_chapter() -> void:
    var count: int = Factory.COUNT
    for board in [10, 20, 30, count]:
        expect(Chapters.is_last_in_chapter(board - 1, count), "board %d ends a chapter" % board)
    for board in [1, 9, 11, 19, 21]:
        expect(not Chapters.is_last_in_chapter(board - 1, count), "board %d does not end a chapter" % board)


## Solves a journey board through the game's move function.
func _solve(scene: Node, index: int) -> void:
    for cell in Rules.ship_cells(Factory.reference_solution(index)):
        scene._set_entry(int(cell), 1)


func _check_scene() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.visible, "the chapter label shows on a journey board")
    expect(scene.chapter_label.text.begins_with(Chapters.line(0, Factory.COUNT)),
        "the journey board shows its chapter line first (got \"%s\")" % scene.chapter_label.text)

    # Solve boards 1 to 9: no chapter note yet. Board 10 completes chapter 1.
    for index in range(9):
        _solve(scene, index)
        expect(not scene.status_label.text.contains("Chapter complete"),
            "no chapter note after board %d" % (index + 1))
        scene._next()
        await process_frame
    expect(int(scene.state["level"]) == 9, "reached board 10")
    _solve(scene, 9)
    expect(scene.status_label.text.contains("Chapter complete: %s." % Chapters.NAMES[0]),
        "board 10 completes chapter 1 (got \"%s\")" % scene.status_label.text)
    scene._next()
    await process_frame
    expect(scene.chapter_label.text.begins_with(Chapters.line(10, Factory.COUNT)),
        "board 11 shows chapter 2 (got \"%s\")" % scene.chapter_label.text)

    # Today's board has no chapter line.
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.text.find("Chapter") == -1,
        "the chapter part is hidden on today's board")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible, "the chapter label returns after Back to my boards")

    scene.queue_free()
    await process_frame
    _clean()


func _run() -> void:
    _check_names()
    _check_lines()
    _check_last_in_chapter()
    await _check_scene()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
