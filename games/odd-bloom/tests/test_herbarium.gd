extends SceneTree
## Herbarium pages (one per finished chapter): page logic, read-only milestone loading,
## text, motif choice, strip size, and the journey/side-trip visibility on the real scene.

const Herbarium = preload("res://scripts/herbarium.gd")
const HerbariumStrip = preload("res://scripts/herbarium_strip.gd")
const Factory = preload("res://scripts/pattern_factory.gd")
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
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("herbarium watchdog")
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


func _write_raw(content: String) -> void:
    var file := FileAccess.open(Milestones.PATH, FileAccess.WRITE)
    file.store_string(content)


func _keys(from: int, to: int) -> Array:
    var keys: Array = []
    for i in range(from, to + 1):
        keys.append(str(i))
    return keys


func _button_named(scene: Node, text_value: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        var button := node as Button
        if button != null and button.text == text_value:
            return button
    return null


func _check_pages() -> void:
    var count: int = Factory.COUNT
    var empty: Array = Herbarium.pages([], count)
    expect(empty.size() == 20 and Herbarium.pressed_count(empty) == 0, "no keys give 20 unpressed pages")

    var first_page: Array = Herbarium.pages(_keys(0, 9), count)
    expect(first_page[0] == true, "keys 0..9 press page 0")
    expect(Herbarium.pressed_count(first_page) == 1, "keys 0..9 press only page 0")

    var almost: Array = Herbarium.pages(_keys(0, 8), count)
    expect(Herbarium.pressed_count(almost) == 0, "keys 0..8 press no page")

    var second: Array = Herbarium.pages(_keys(10, 19), count)
    expect(second[1] == true and Herbarium.pressed_count(second) == 1, "keys 10..19 press only page 1")

    var all_keys: Array = _keys(0, count - 1)
    expect(Herbarium.pressed_count(Herbarium.pages(all_keys, count)) == 20, "all 200 keys press all 20 pages")

    var integer_keys: Array = []
    for i in range(10):
        integer_keys.append(i)
    expect(Herbarium.pages(integer_keys, count)[0] == true, "integer keys 0..9 press page 0")


func _check_load_solved() -> void:
    Milestones.clear_all()
    expect(Herbarium.load_solved().is_empty(), "missing milestones file loads as no keys")

    _write_raw("garbage")
    expect(Herbarium.load_solved().is_empty(), "bad JSON loads as no keys")

    _write_raw('{"solved": "x"}')
    expect(Herbarium.load_solved().is_empty(), "non-array solved loads as no keys")

    _write_raw("[1, 2]")
    expect(Herbarium.load_solved().is_empty(), "non-dictionary JSON loads as no keys")

    _write_raw('{"solved": ["0", "1"]}')
    var before: String = FileAccess.get_file_as_string(Milestones.PATH)
    expect(Herbarium.load_solved() == ["0", "1"], "solved keys load from the file")
    var after: String = FileAccess.get_file_as_string(Milestones.PATH)
    expect(before == after, "load_solved leaves the milestones file unchanged")

    Milestones.clear_all()


func _check_text_and_motifs() -> void:
    expect(Herbarium.text(Herbarium.pages([], Factory.COUNT)) == "Herbarium: 0 of 20 pages pressed.",
        "empty herbarium text")
    expect(Herbarium.text(Herbarium.pages(_keys(0, 9), Factory.COUNT)) == "Herbarium: 1 of 20 pages pressed.",
        "one page text")

    for c in range(20):
        var motif: Dictionary = Herbarium.motif_for(c)
        for field in ["petals", "rings", "leaves", "style", "mark"]:
            expect(motif.has(field), "motif %d has field %s" % [c, field])
        var board: Dictionary = Factory.make(c * 10)
        var expected: Dictionary = board["cards"][1 if board["answer"] == 0 else 0]
        expect(motif == expected, "motif %d is the typical flower of board %d" % [c, c * 10])


func _check_strip() -> void:
    var strip: Control = HerbariumStrip.new()
    expect(strip.custom_minimum_size.x <= 339.0, "strip fits a 375 pt screen (%s)" % str(strip.custom_minimum_size))
    expect(strip.custom_minimum_size == Vector2(292, 52), "strip size is 292 by 52 (%s)" % str(strip.custom_minimum_size))
    strip.free()


func _check_scene() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    expect(scene.herbarium_label.text == "Herbarium: 0 of 20 pages pressed.",
        "scene starts with an empty herbarium (%s)" % scene.herbarium_label.text)
    expect(scene.herbarium_label.visible and scene.herbarium_strip.visible, "herbarium is visible on the journey")

    for i in range(10):
        Milestones.record(str(i), Factory.COUNT)
    scene._refresh()
    expect(scene.herbarium_label.text == "Herbarium: 1 of 20 pages pressed.",
        "ten solved boards press one page (%s)" % scene.herbarium_label.text)

    scene._toggle_practice()
    expect(not scene.herbarium_label.visible and not scene.herbarium_strip.visible,
        "herbarium is hidden in practice")
    scene._toggle_practice()
    expect(scene.herbarium_label.visible and scene.herbarium_strip.visible,
        "herbarium returns after practice")

    _button_named(scene, "Today's board").pressed.emit()
    expect(not scene.herbarium_label.visible and not scene.herbarium_strip.visible,
        "herbarium is hidden on today's board")
    _button_named(scene, "Back to my boards").pressed.emit()
    expect(scene.herbarium_label.visible, "herbarium returns on the journey")

    # Finishing chapter two (boards 11..20) with page one already pressed: a new page for chapter two.
    Milestones.clear_all()
    for i in range(0, 9):
        Milestones.record(str(i), Factory.COUNT)
    Progress.set_round(scene.state, 9)
    scene._load_round()
    scene._choose(int(scene.board["answer"]))
    expect(scene.status.text.contains("A page is pressed in your herbarium."),
        "solving the last board of a chapter that presses its page says so (%s)" % scene.status.text)
    expect(scene.herbarium_label.text == "Herbarium: 1 of 20 pages pressed.",
        "solving the chapter's last board updates the herbarium (%s)" % scene.herbarium_label.text)

    scene.queue_free()
    await process_frame


func _run() -> void:
    _clean()
    _check_pages()
    _check_load_solved()
    _check_text_and_motifs()
    _check_strip()
    await _check_scene()
    _clean()
    print("herbarium checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
