extends SceneTree
## Themed chapters (QA checklist L9): the names, the chapter line on the real scene, that
## today's garden hides the chapter line, and the chapter-complete solve message.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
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


func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame


func _cleanup() -> void:
    DailyBoard.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _run() -> void:
    _cleanup()
    var count: int = Factory.COUNT
    var names: Array = Chapters.NAMES
    expect(names.size() == ceili(float(count) / Chapters.SIZE), "one name per chapter of ten")
    var seen: Dictionary = {}
    for name in names:
        var text: String = str(name)
        expect(text.strip_edges() != "", "chapter name is not empty")
        expect(text.length() <= 20, "chapter name is 20 characters or fewer: %s" % text)
        expect(text.split(" ").size() <= 3, "chapter name is 1 to 3 words: %s" % text)
        expect(not seen.has(text), "chapter names are distinct: %s" % text)
        seen[text] = true

    expect(Chapters.line(1, count) == "Chapter 1 of 10 · Spring Border", "line for garden 1")
    expect(Chapters.line(10, count) == "Chapter 1 of 10 · Spring Border", "line for garden 10")
    expect(Chapters.line(11, count) == "Chapter 2 of 10 · Blossom Walk", "line for garden 11")
    expect(Chapters.line(count, count) == "Chapter 10 of 10 · Winter Hearth", "line for the final garden")
    for garden in range(10, count + 1, 10):
        expect(Chapters.is_last_in_chapter(garden, count), "garden %d ends a chapter" % garden)
    expect(Chapters.is_last_in_chapter(count, count), "the final garden ends a chapter")
    for garden in [1, 9, 11, 55, 99]:
        expect(not Chapters.is_last_in_chapter(garden, count), "garden %d does not end a chapter" % garden)

    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _settle(4)
    var garden: int = int(scene.state["level"]) + 1
    scene._open_map()
    await _settle(2)
    expect(scene.map_chapter_title.is_visible_in_tree(), "the garden map names the chapter")
    expect(scene.map_chapter_title.text == Chapters.line(garden, count),
        "the map opens on the journey's chapter: %s" % scene.map_chapter_title.text)
    expect(scene.goal_label.is_visible_in_tree() and not scene.goal_label.text.contains("Chapter"),
        "the goal line under the tiles does not repeat the chapter: %s" % scene.goal_label.text)
    scene._close_map()

    scene.daily_button.pressed.emit()
    await _settle(2)
    expect(not scene.heading.text.contains("Chapter") and not scene.map_overlay.visible,
        "no chapter is named while today's garden is open")
    scene.daily_button.pressed.emit()
    await _settle(2)
    scene._open_map()
    await _settle(2)
    expect(scene.map_chapter_title.is_visible_in_tree() and scene.map_chapter_title.text == Chapters.line(garden, count),
        "the chapter returns with the journey")
    scene._close_map()

    # Solving the tenth garden names the finished chapter in the solve message.
    Progress.change_level(scene.state, 9)
    scene._load_puzzle()
    await _settle(2)
    for rect in Factory.solution(9):
        scene._tap_cell(rect[0], rect[1])
        scene._tap_cell(rect[0] + rect[2] - 1, rect[1] + rect[3] - 1)
    await _settle(2)
    expect(Rules.complete(scene.puzzle, scene.state["rectangles"]), "garden 10 is solved through the game")
    expect(scene.status.text.contains("Chapter complete: Spring Border."),
        "solving garden 10 names the chapter: %s" % scene.status.text)

    scene.queue_free()
    await _settle(2)
    _cleanup()
    print("chapters checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
