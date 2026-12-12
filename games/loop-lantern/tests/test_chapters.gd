extends SceneTree
## Themed chapters (QA checklist L9): the names cover every chapter and read well; the
## chapter line is right for the first, tenth, eleventh and last boards; each tenth
## board (and the last one) is a chapter end; on the real scene the chapter line shows
## for journey boards and is hidden while today's board is open; solving a chapter's
## last board adds its completion line to the solve message.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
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


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await process_frame
    await process_frame


func _tap_edge(scene: Node, edge: int) -> void:
    for cell in range(Rules.cell_count(scene.level)):
        var sides: Array = Rules.cell_edges(scene.level, cell)
        for side in range(4):
            if int(sides[side]) == edge:
                scene._select_cell(cell)
                scene._toggle(side)
                return


func _check_names() -> void:
    var count: int = Factory.COUNT
    var names: Array = Chapters.NAMES
    expect(names.size() == int(ceil(float(count) / float(Chapters.SIZE))),
        "one chapter name per ten boards (got %d)" % names.size())
    var seen: Dictionary = {}
    for name in names:
        expect(str(name) != "", "no chapter name is empty")
        expect(str(name).length() <= 20, "chapter name fits 20 characters: %s" % name)
        expect(not seen.has(name), "chapter names are distinct: %s" % name)
        seen[name] = true


func _check_lines() -> void:
    var count: int = Factory.COUNT
    var chapters: int = Chapters.NAMES.size()
    expect(Chapters.line(0, count) == "Chapter 1 of %d · %s" % [chapters, Chapters.NAMES[0]],
        "board 1 is in chapter 1 (got \"%s\")" % Chapters.line(0, count))
    expect(Chapters.line(9, count) == "Chapter 1 of %d · %s" % [chapters, Chapters.NAMES[0]],
        "board 10 is still in chapter 1")
    expect(Chapters.line(10, count) == "Chapter 2 of %d · %s" % [chapters, Chapters.NAMES[1]],
        "board 11 starts chapter 2 (got \"%s\")" % Chapters.line(10, count))
    expect(Chapters.line(count - 1, count) == "Chapter %d of %d · %s" % [chapters, chapters, Chapters.NAMES[chapters - 1]],
        "the last board is in the last chapter (got \"%s\")" % Chapters.line(count - 1, count))


func _check_chapter_ends() -> void:
    var count: int = Factory.COUNT
    for board in range(1, count + 1):
        var expected: bool = board % Chapters.SIZE == 0 or board == count
        expect(Chapters.is_last_in_chapter(board - 1, count) == expected,
            "board %d chapter end is %s" % [board, expected])


func _run() -> void:
    _clean()
    _check_names()
    _check_lines()
    _check_chapter_ends()

    # Journey board: the chapter line shows.
    var scene: Node = await _open_scene()
    expect(scene.chapter_label.visible, "the chapter line shows on a journey board")
    expect(scene.chapter_label.text.begins_with(Chapters.line(int(scene.state["level"]), Factory.COUNT)),
        "the chapter line matches the journey board (got \"%s\")" % scene.chapter_label.text)
    expect(scene.heading.text.begins_with("LOOP 1 OF %d" % Factory.COUNT),
        "the heading is unchanged")

    # Today's board: the chapter line is hidden.
    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.text.contains("Chapter"), "the chapter line is hidden on today's board")
    expect(not scene.chapter_label.text.begins_with(Chapters.line(0, Factory.COUNT)),
        "today's meta line never leads with the journey chapter")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible, "the chapter line returns after Back to my boards")
    await _close_scene(scene)

    # Solving the tenth board adds the chapter completion line to the solve message.
    scene = await _open_scene()
    Progress.set_level(scene.state, 9)
    scene._load_level()
    expect(scene.chapter_label.text.begins_with(Chapters.line(9, Factory.COUNT)),
        "board 10 shows its chapter line")
    for edge in Factory.reference_edges(9):
        if int(scene.state["entries"][int(edge)]) == 0:
            _tap_edge(scene, int(edge))
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 10 is solved through moves")
    expect(scene.feedback.text.contains("Chapter complete: %s." % Chapters.name_of(9)),
        "the solve message names the chapter (got \"%s\")" % scene.feedback.text)
    await _close_scene(scene)

    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
