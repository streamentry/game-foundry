extends SceneTree
## Themed chapters (L9): names are distinct, short and complete; the chapter line and the
## chapter-complete note show on the real journey scene; today's board has no chapter.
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


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _run() -> void:
    _clean()
    var count: int = Factory.COUNT
    var names: Array = Chapters.NAMES

    expect(names.size() == int((count + Chapters.SIZE - 1) / Chapters.SIZE),
        "one name per chapter (%d)" % names.size())
    var distinct: Dictionary = {}
    for name in names:
        expect(str(name) != "", "no empty chapter name")
        expect(str(name).length() <= 20, "name fits in 20 characters: %s" % name)
        distinct[str(name)] = true
    expect(distinct.size() == names.size(), "chapter names are distinct")

    expect(Chapters.line(1, count) == "Chapter 1 of 12 · Early Dew", "line for puzzle 1")
    expect(Chapters.line(10, count) == "Chapter 1 of 12 · Early Dew", "line for puzzle 10")
    expect(Chapters.line(11, count) == "Chapter 2 of 12 · Quiet Harbor", "line for puzzle 11")
    expect(Chapters.line(count, count) == "Chapter 12 of 12 · Thaw Morning", "line for the final puzzle")

    for board in range(1, count + 1):
        var expected: bool = board % Chapters.SIZE == 0 or board == count
        expect(Chapters.is_last_in_chapter(board, count) == expected,
            "is_last_in_chapter(%d) is %s" % [board, expected])

    # The real scene: the chapter line shows on the journey and hides on today's board.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _frames(4)
    expect(scene.chapter_label.visible, "chapter label shows on the journey")
    expect(scene.chapter_label.text == Chapters.line(int(scene.state["level"]) + 1, count),
        "chapter label shows the journey puzzle's line")
    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.visible and scene.chapter_label.text == "",
        "chapter label is hidden on today's board")
    scene.daily_button.pressed.emit()
    scene.queue_free()
    await _frames(2)

    # Solving puzzle 10 finishes chapter 1 and says so in the solve message.
    _clean()
    scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _frames(4)
    Progress.set_level(scene.state, 9)
    scene._load_level()
    var solution: Array = Factory.reference_solution(9)
    var blank: Array = Rules.blank(scene.level)
    for index in range(blank.size()):
        if int(blank[index]) == 0:
            scene._set_entry(index, int(solution[index]))
    expect(Rules.complete(scene.level, scene.state["entries"]), "puzzle 10 is solved")
    expect(scene.status_label.text.find("Chapter complete: Early Dew.") >= 0,
        "the solve message names the finished chapter (got \"%s\")" % scene.status_label.text)
    scene.queue_free()
    await _frames(2)

    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
