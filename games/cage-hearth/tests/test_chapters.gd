extends SceneTree
## Themed chapters (L9): name list shape, the chapter line on journey puzzles, the label
## hidden while today's board is open, and the chapter-complete message on the real scene.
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


func _check_names() -> void:
    var count: int = Factory.COUNT
    var expected: int = int(ceili(float(count) / Chapters.SIZE))
    expect(Chapters.NAMES.size() == expected, "chapter names count is ceil(COUNT / 10) = %d (got %d)" % [expected, Chapters.NAMES.size()])
    var seen: Dictionary = {}
    for name in Chapters.NAMES:
        expect(str(name).strip_edges() != "", "no chapter name is empty")
        expect(str(name).length() <= 20, "chapter name fits 20 characters: %s" % name)
        expect(not seen.has(name), "chapter names are distinct: %s" % name)
        seen[name] = true
    expect(Chapters.line(1, count) == "Chapter 1 of %d · %s" % [expected, Chapters.NAMES[0]],
        "line() for puzzle 1 (got %s)" % Chapters.line(1, count))
    expect(Chapters.line(10, count).begins_with("Chapter 1 of "), "puzzle 10 is still chapter 1")
    expect(Chapters.line(11, count).begins_with("Chapter 2 of "), "puzzle 11 starts chapter 2")
    expect(Chapters.line(count, count).begins_with("Chapter %d of " % expected),
        "the last puzzle is in the last chapter")
    for level in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(level, count), "puzzle %d ends a chapter" % level)
    expect(Chapters.is_last_in_chapter(count, count), "the last puzzle ends a chapter")
    expect(not Chapters.is_last_in_chapter(9, count), "puzzle 9 does not end a chapter")
    expect(not Chapters.is_last_in_chapter(11, count), "puzzle 11 does not end a chapter")


func _solve_through_moves(scene: Node, level_index: int) -> void:
    var answer: Array = Factory.reference_solution(level_index)
    var blank: Array = Rules.blank(Factory.make(level_index))
    for i in range(answer.size()):
        if int(blank[i]) == 0:
            scene._set_entry(i, int(answer[i]))


func _run() -> void:
    _clean()
    _check_names()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var label: Label = scene.chapter_label
    expect(label != null, "the chapter label exists")
    expect(label.text.contains(Chapters.line(1, Factory.COUNT)), "the journey puzzle shows its chapter line (got %s)" % label.text)
    expect(label.get_theme_font_size("font_size") >= 16, "the chapter label is at least 16 px")

    scene.daily_button.pressed.emit()
    expect(not label.text.contains(Chapters.line(1, Factory.COUNT)), "the chapter line is absent while today's board is open")
    scene.daily_button.pressed.emit()
    expect(label.text.contains(Chapters.line(1, Factory.COUNT)), "the chapter line returns with the journey")

    # Solving the last puzzle of chapter 1 (puzzle 10) adds the chapter-complete line.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    _solve_through_moves(scene, 9)
    expect(Rules.complete(scene.level, scene.state["entries"]), "puzzle 10 is solved")
    expect(scene.feedback.text.contains("Chapter complete: %s." % Chapters.name_of(10)),
        "the solve message names the finished chapter (got %s)" % scene.feedback.text)

    # Solving puzzle 11 does not add a chapter line.
    Progress.set_level(scene.state, 10)
    scene._load_level()
    _solve_through_moves(scene, 10)
    expect(Rules.complete(scene.level, scene.state["entries"]), "puzzle 11 is solved")
    expect(not scene.feedback.text.contains("Chapter complete"), "no chapter message mid-chapter")

    scene.queue_free()
    await process_frame
    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
