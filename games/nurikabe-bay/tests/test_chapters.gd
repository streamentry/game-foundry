extends SceneTree
## Themed chapters (QA L9): names, the journey line, last-board detection, the chapter
## label on the real scene (shown on journey boards, hidden on today's board) and the
## "Chapter complete" note on the solve of a chapter's last board.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Chapters = preload("res://scripts/chapters.gd")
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
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    var count: int = Factory.COUNT
    var chapters: int = int(ceil(float(count) / float(Chapters.SIZE)))

    # Names.
    expect(Chapters.NAMES.size() == chapters, "one name per chapter (%d)" % chapters)
    var seen: Dictionary = {}
    for chapter_name in Chapters.NAMES:
        var text: String = str(chapter_name)
        expect(text.strip_edges() != "", "no empty chapter name")
        expect(text.length() <= 20, "name fits in 20 characters: %s" % text)
        expect(text.split(" ").size() <= 3, "name has at most three words: %s" % text)
        expect(not seen.has(text), "chapter names are distinct: %s" % text)
        seen[text] = true

    # The journey line for boards 1, 10, 11 and the last board (levels are 0-based).
    expect(Chapters.line(0, count) == "Chapter 1 of %d · %s" % [chapters, Chapters.NAMES[0]],
        "board 1 is in chapter 1")
    expect(Chapters.line(9, count) == "Chapter 1 of %d · %s" % [chapters, Chapters.NAMES[0]],
        "board 10 is still in chapter 1")
    expect(Chapters.line(10, count) == "Chapter 2 of %d · %s" % [chapters, Chapters.NAMES[1]],
        "board 11 starts chapter 2")
    expect(Chapters.line(count - 1, count) == "Chapter %d of %d · %s" % [chapters, chapters, Chapters.NAMES[chapters - 1]],
        "the last board is in the last chapter")

    # Last board of each chapter: boards 10, 20, ... and the final board.
    var mismatches: int = 0
    for level in range(count):
        var expected: bool = (level + 1) % Chapters.SIZE == 0 or level == count - 1
        if Chapters.is_last_in_chapter(level, count) != expected:
            mismatches += 1
    expect(mismatches == 0, "is_last_in_chapter matches boards 10, 20, ... and the last board")
    expect(Chapters.is_last_in_chapter(9, count) and Chapters.is_last_in_chapter(count - 1, count),
        "board 10 and the last board end a chapter")
    expect(not Chapters.is_last_in_chapter(8, count) and not Chapters.is_last_in_chapter(10, count),
        "boards 9 and 11 do not end a chapter")

    # The real scene: the label on the journey, hidden on today's board.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var journey_level: int = int(scene.state["level"])
    expect(scene.chapter_label.visible, "the chapter label shows on a journey board")
    expect(scene.chapter_label.text.begins_with(Chapters.line(journey_level, count)),
        "the chapter label shows the journey line first")

    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.text.find("Chapter") == -1,
        "the chapter part is hidden while today's board is open")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible and scene.chapter_label.text.begins_with(Chapters.line(journey_level, count)),
        "the chapter label returns after Back to my bays")

    # Solving the last board of chapter 1 (board 10) adds the chapter note to the solve line.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    var reference: Array = Factory.reference_solution(9)
    var blank: Array = Rules.blank(scene.level)
    for id in range(reference.size()):
        var taps: int = 0
        while int(blank[id]) == 0 and int(scene.state["entries"][id]) != int(reference[id]) and taps < 3:
            scene._tap(id)
            taps += 1
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 10 is solved")
    expect(scene.feedback.text.ends_with("Chapter complete: %s." % Chapters.NAMES[0]),
        "the solve line names the completed chapter (got \"%s\")" % scene.feedback.text)
    scene.queue_free()
    await process_frame

    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
