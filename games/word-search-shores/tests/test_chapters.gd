extends SceneTree
## Chapters of the journey (L9): names, the chapter line, the last board of each
## chapter, and the chapter label on the real scene (journey only, hidden on today's board).
const Factory = preload("res://scripts/level_factory.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(30.0)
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
    expect(names.size() == int(ceil(float(count) / Chapters.SIZE)),
        "one chapter name per ten boards (got %d)" % names.size())
    var seen := {}
    for name in names:
        var text := str(name)
        expect(text != "", "chapter names are not empty")
        expect(text.length() <= 20, "chapter name fits in 20 characters: %s" % text)
        expect(not seen.has(text), "chapter names are distinct: %s" % text)
        seen[text] = true

    expect(Chapters.line(1, count) == "Chapter 1 of 18 · Driftwood Edge",
        "board 1 line (got \"%s\")" % Chapters.line(1, count))
    expect(Chapters.line(10, count) == "Chapter 1 of 18 · Driftwood Edge",
        "board 10 is still chapter 1 (got \"%s\")" % Chapters.line(10, count))
    expect(Chapters.line(11, count) == "Chapter 2 of 18 · Low Tide Flats",
        "board 11 starts chapter 2 (got \"%s\")" % Chapters.line(11, count))
    expect(Chapters.line(count, count) == "Chapter 18 of 18 · Starlit Shore",
        "the last board is in chapter 18 (got \"%s\")" % Chapters.line(count, count))

    for board in range(1, count + 1):
        var last: bool = board % 10 == 0 or board == count
        expect(Chapters.is_last_in_chapter(board, count) == last,
            "is_last_in_chapter(%d) is %s" % [board, str(last)])

    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    expect(scene.chapter_label.visible, "the chapter label shows on a journey board")
    expect(scene.chapter_label.text.contains(Chapters.line(1, count)),
        "the chapter label shows the journey line (got \"%s\")" % scene.chapter_label.text)
    expect(scene.chapter_label.get_theme_font_size("font_size") >= 16,
        "the chapter label is at least 16 px")

    scene.daily_button.pressed.emit()
    expect(not scene.chapter_label.text.contains(Chapters.line(1, count)), "the chapter line is hidden on today's board")
    scene.daily_button.pressed.emit()
    expect(scene.chapter_label.visible and scene.chapter_label.text.contains(Chapters.line(1, count)),
        "the chapter label returns with the journey")

    # Finishing board 10 completes chapter 1 and says so on the solve line.
    Progress.set_level(scene.state, 9)
    scene._load_level()
    for path in Factory.reference_paths(9):
        scene._tap(int(path[0]))
        scene._tap(int(path[path.size() - 1]))
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 10 is solved through the taps")
    expect(scene.result.text.contains("Chapter complete: Driftwood Edge."),
        "the solve line names the finished chapter (got \"%s\")" % scene.result.text)

    scene.queue_free()
    await process_frame
    _clean()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
