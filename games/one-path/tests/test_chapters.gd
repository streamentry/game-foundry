extends SceneTree
## Themed chapters (QA checklist L9): names, chapter lines and boundaries, plus the chapter
## label and the chapter-complete message on the real scene. Today's board shows no chapter.

const Chapters = preload("res://scripts/chapters.gd")
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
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
    expect(Chapters.line(1, count) == "Chapter 1 of %d · Dawn Causeway" % expected_chapters,
        "line for puzzle 1 (%s)" % Chapters.line(1, count))
    expect(Chapters.line(10, count) == "Chapter 1 of %d · Dawn Causeway" % expected_chapters,
        "line for puzzle 10 (%s)" % Chapters.line(10, count))
    expect(Chapters.line(11, count) == "Chapter 2 of %d · Harbor Steps" % expected_chapters,
        "line for puzzle 11 (%s)" % Chapters.line(11, count))
    expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [expected_chapters, expected_chapters, Chapters.NAMES[expected_chapters - 1]],
        "line for the last puzzle (%s)" % Chapters.line(count, count))
    for level in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(level, count), "puzzle %d ends a chapter" % level)
    expect(Chapters.is_last_in_chapter(count, count), "the final puzzle ends a chapter")
    expect(not Chapters.is_last_in_chapter(9, count), "puzzle 9 does not end a chapter")
    expect(not Chapters.is_last_in_chapter(11, count), "puzzle 11 does not end a chapter")


## Solves the current journey puzzle through the game's own move function.
func _solve(scene: Node) -> void:
    for node in Factory.reference_trail(int(scene.state["level"])):
        scene._select_node(int(node))


func _run() -> void:
    _clean()
    _check_helpers()
    var count: int = Factory.COUNT

    # Journey puzzle one shows its chapter line.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.text.begins_with(Chapters.line(1, count)),
        "journey puzzle one shows its chapter line (%s)" % scene.chapter_label.text)
    expect(scene.chapter_label.visible, "the chapter label is visible on the journey")

    # A solve in the middle of a chapter says nothing about chapters.
    _solve(scene)
    expect(Rules.complete(scene.graph, scene.state["path"]), "puzzle one is solved through the game")
    expect(not scene.status_label.text.contains("Chapter complete"),
        "no chapter message after a solve in the middle of a chapter")

    # Puzzle ten ends chapter one: the solve message names it.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    expect(scene.chapter_label.text.begins_with(Chapters.line(10, count)), "puzzle ten shows its chapter line")
    _solve(scene)
    expect(scene.status_label.text.contains("Chapter complete: %s." % Chapters.name_of(10)),
        "solving puzzle ten names the finished chapter (%s)" % scene.status_label.text)

    # Today's board shows no chapter line.
    _button_named(scene, "Today's board").pressed.emit()
    expect(scene._in_daily(), "today's board is open")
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
