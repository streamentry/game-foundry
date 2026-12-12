extends SceneTree
## Journey chapters (L9): one name per ten boards, distinct short names, the chapter
## line on journey boards only, and the chapter-complete note on the solve message.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    var count: int = Factory.COUNT
    var total: int = ceili(float(count) / float(Chapters.SIZE))
    var names: Array = Chapters.NAMES

    expect(names.size() == total, "one chapter name per ten boards (%d names)" % total)
    var seen: Dictionary = {}
    for item in names:
        var text: String = str(item)
        expect(not text.strip_edges().is_empty(), "chapter name is not empty")
        expect(text.length() <= 20, "chapter name is at most 20 characters: " + text)
        expect(text.split(" ", false).size() <= 3, "chapter name is at most 3 words: " + text)
        expect(not seen.has(text), "chapter names are distinct: " + text)
        seen[text] = true

    expect(Chapters.line(1, count) == "Chapter 1 of %d · %s" % [total, names[0]],
        "line for board 1 names the first chapter")
    expect(Chapters.line(10, count) == "Chapter 1 of %d · %s" % [total, names[0]],
        "line for board 10 is still the first chapter")
    expect(Chapters.line(11, count) == "Chapter 2 of %d · %s" % [total, names[1]],
        "line for board 11 starts the second chapter")
    expect(Chapters.line(count, count) == "Chapter %d of %d · %s" % [total, total, names[total - 1]],
        "line for the last board names the last chapter")

    var wrong_last: int = 0
    for board in range(1, count + 1):
        var expected_last: bool = board % Chapters.SIZE == 0 or board == count
        if Chapters.is_last_in_chapter(board, count) != expected_last:
            wrong_last += 1
    expect(wrong_last == 0, "is_last_in_chapter is true only on boards 10, 20, ... and %d" % count)

    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    var board_no: int = int(app.state["level"]) + 1
    expect(app.chapter_label.visible, "chapter label is shown on a journey board")
    expect(app.chapter_label.text.contains(Chapters.line(board_no, count)),
        "meta line shows the chapter line for the journey board")
    expect(app.chapter_label.get_theme_font_size("font_size") >= 16, "chapter label is at least 16 px")

    app.daily_button.pressed.emit()
    await process_frame
    expect(not app.chapter_label.text.contains(Chapters.line(board_no, count)),
        "chapter line is hidden while Today's board is open")

    app.daily_button.pressed.emit()
    await process_frame
    expect(app.chapter_label.visible and app.chapter_label.text.contains(Chapters.line(board_no, count)),
        "chapter line returns after Back to my boards")

    # Solving board 10 finishes the first chapter and says so in the solve message.
    Progress.set_level(app.state, 9)
    app._load_level()
    var answer: Array = Factory.reference_solution(9)
    for i in range(answer.size()):
        if int(answer[i]) > 0:
            var tube: Array = app.level["tubes"][i]
            app._tap(int(tube[int(answer[i]) - 1]))
    expect(Rules.complete(app.level, app.state["entries"]), "board 10 solves through the move path")
    expect(app.feedback.text.contains("Chapter complete: %s." % names[0]),
        "solving board 10 names the finished chapter in the solve message")

    _clean()
    app.queue_free()
    await process_frame
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
