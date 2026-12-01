extends SceneTree
## Themed chapters of journey rounds (QA checklist L9): names are well formed, the
## chapter line is right at the edges, the chapter label shows on journey rounds and is
## hidden on today's board, and finishing a chapter's last round says so.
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


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


## Sets every square to the reference answer through the game's own mark function.
func _solve_through_marks(scene: Node, level_index: int) -> void:
    var shaded: Array = Factory.reference_shades(level_index)
    var total: int = int(scene.level["size"]) * int(scene.level["size"])
    for i in range(total):
        var target: int = 1 if shaded.has(i) else 0
        if int(scene.state["entries"][i]) != target:
            scene._set_entry(i, target)


func _run() -> void:
    _clean()
    var count: int = Factory.COUNT
    var names: Array = Chapters.NAMES
    var expected_chapters: int = int(ceil(float(count) / float(Chapters.SIZE)))

    # Names: count, distinct, length and no empty names.
    expect(names.size() == expected_chapters, "one name per chapter (%d)" % expected_chapters)
    var seen: Dictionary = {}
    for name in names:
        var text: String = str(name)
        expect(text.strip_edges() != "", "a chapter name is not empty")
        expect(text.length() <= 20, "chapter name fits in 20 characters: %s" % text)
        expect(text.split(" ").size() <= 3, "chapter name is 1 to 3 words: %s" % text)
        expect(not seen.has(text), "chapter names are distinct: %s" % text)
        seen[text] = true

    # Line text at the edges of the journey.
    expect(Chapters.line(1, count) == "Chapter 1 of %d · %s" % [expected_chapters, names[0]],
        "round 1 shows chapter 1")
    expect(Chapters.line(10, count) == "Chapter 1 of %d · %s" % [expected_chapters, names[0]],
        "round 10 is still chapter 1")
    expect(Chapters.line(11, count) == "Chapter 2 of %d · %s" % [expected_chapters, names[1]],
        "round 11 starts chapter 2")
    expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [expected_chapters, expected_chapters, names[expected_chapters - 1]],
        "the last round shows the last chapter")

    # Last round in a chapter.
    expect(Chapters.is_last_in_chapter(10, count), "round 10 ends chapter 1")
    expect(Chapters.is_last_in_chapter(20, count), "round 20 ends chapter 2")
    expect(Chapters.is_last_in_chapter(count, count), "the final round ends its chapter")
    expect(not Chapters.is_last_in_chapter(11, count), "round 11 does not end a chapter")
    expect(not Chapters.is_last_in_chapter(1, count), "round 1 does not end a chapter")

    # On the real scene: the journey round shows the line; today's board hides it.
    var scene: Node = await _open_scene()
    expect(scene.chapter_label.visible, "the chapter label shows on a journey round")
    expect(scene.chapter_label.text == Chapters.line(1, count),
        "the journey round's chapter label matches Chapters.line (got \"%s\")" % scene.chapter_label.text)
    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.visible and scene.chapter_label.text == "",
        "the chapter label is hidden while today's board is open")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible, "the chapter label returns with the journey")

    # Solving the last round of chapter 1 says so on the status line.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    _solve_through_marks(scene, 9)
    expect(Rules.complete(scene.level, scene.state["entries"]), "journey round 10 is solved")
    expect(scene.status_label.text.contains("Chapter complete: %s." % names[0]),
        "the status line names the finished chapter (got \"%s\")" % scene.status_label.text)
    scene.queue_free()
    await process_frame
    await process_frame

    # Solving an ordinary round does not announce a chapter.
    scene = await _open_scene()
    Progress.set_level(scene.state, 0)
    scene._load_level()
    _solve_through_marks(scene, 0)
    expect(Rules.complete(scene.level, scene.state["entries"]), "journey round 1 is solved")
    expect(not scene.status_label.text.contains("Chapter complete"), "round 1 does not announce a chapter")
    scene.queue_free()
    await process_frame
    await process_frame

    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
