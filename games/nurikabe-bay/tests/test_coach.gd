extends SceneTree
## First-bay coach: pure step rules, the local step save, and the coach panel on the real scene.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Coach = preload("res://scripts/coach.gd")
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
        push_error("coach test watchdog")
        quit(1))
    call_deferred("_run")


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _clean() -> void:
    _remove(Coach.PATH)
    _remove(Progress.FILE_PATH)


func _entries(size: int, values: Dictionary) -> Array:
    var result: Array = []
    for i in range(size):
        result.append(int(values.get(i, 0)))
    return result


func _pure_checks() -> void:
    var known: Dictionary = {0: 3}
    var empty: Array = _entries(16, {})
    expect(Coach.advance(1, empty, known, false) == 1, "a blank board keeps step 1")
    expect(Coach.advance(1, _entries(16, {5: 1}), known, false) == 2, "a non-clue sea moves 1 to 2")
    expect(Coach.advance(2, _entries(16, {5: 2}), known, false) == 3, "a non-clue land moves 2 to 3")
    expect(Coach.advance(2, _entries(16, {0: 2}), known, false) == 2, "a clue cell that is land does not move 2 to 3")
    expect(Coach.advance(1, _entries(16, {5: 1, 6: 2}), known, false) == 3, "sea and land together move 1 to 3")
    expect(Coach.advance(1, empty, known, true) == 4, "a solved board finishes the coach from step 1")
    expect(Coach.advance(2, empty, known, true) == 4, "a solved board finishes the coach from step 2")
    expect(Coach.advance(4, empty, known, false) == 4, "step 4 stays 4")
    expect(Coach.advance(4, _entries(16, {5: 1}), known, true) == 4, "step 4 stays 4 when solved")
    expect(Coach.advance(3, empty, known, false) == 3, "step 3 stays until solved")

    for step in [1, 2, 3]:
        expect(not Coach.text_for(step).is_empty(), "tip text for step %d is not empty" % step)
    expect(Coach.text_for(1).begins_with("Tip 1 of 3"), "step 1 text starts with Tip 1 of 3")
    expect(Coach.text_for(2).begins_with("Tip 2 of 3"), "step 2 text starts with Tip 2 of 3")
    expect(Coach.text_for(3).begins_with("Tip 3 of 3"), "step 3 text starts with Tip 3 of 3")
    expect(Coach.text_for(4).is_empty(), "step 4 has no tip text")

    _clean()
    expect(Coach.load_step() == 1, "load_step returns 1 with no file")
    Coach.save_step(3)
    expect(Coach.load_step() == 3, "save then load round-trips step 3")
    Coach.save_step(4)
    expect(Coach.load_step() == 4, "save then load round-trips step 4")
    Coach.save_step(9)
    expect(Coach.load_step() == 1, "an out-of-range step loads as 1")
    var file := FileAccess.open(Coach.PATH, FileAccess.WRITE)
    file.store_string("{not json")
    file.close()
    expect(Coach.load_step() == 1, "invalid JSON loads as 1")
    _clean()


func _free_cells(scene: Node) -> Array:
    var clues: Dictionary = Rules.clues_by_cell(scene.level)
    var free: Array = []
    for id in range(scene.side * scene.side):
        if not clues.has(id):
            free.append(id)
    return free


func _find_button(scene: Node, text: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        if (node as Button).text == text:
            return node as Button
    return null


func _walkthrough() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    expect(scene.coach_panel.visible, "coach panel is visible on a fresh bay 1")
    expect(str(scene.coach_label.text).begins_with("Tip 1 of 3"),
        "coach starts at Tip 1, got '%s'" % scene.coach_label.text)

    var free: Array = _free_cells(scene)
    scene._set_entry(free[0], 1)
    expect(str(scene.coach_label.text).begins_with("Tip 2 of 3"),
        "a non-clue sea moves the coach to Tip 2, got '%s'" % scene.coach_label.text)

    scene._set_entry(free[1], 2)
    expect(str(scene.coach_label.text).begins_with("Tip 3 of 3"),
        "a non-clue land moves the coach to Tip 3, got '%s'" % scene.coach_label.text)
    expect(scene.coach_panel.visible, "coach stays visible until the board is solved")

    var reference: Array = Factory.reference_solution(0)
    for id in free:
        if int(scene.state["entries"][id]) != int(reference[id]):
            scene._set_entry(id, int(reference[id]))
    expect(Rules.complete(scene.level, scene.state["entries"]), "the reference solution completes bay 1")
    expect(not scene.coach_panel.visible, "coach panel hides once bay 1 is solved")
    expect(Coach.load_step() == 4, "the solved coach step is saved as 4")

    scene.queue_free()
    await process_frame
    _clean()


func _got_it_button() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    expect(scene.coach_panel.visible, "coach panel is visible before Got it")
    var button: Button = _find_button(scene, "Got it")
    expect(button != null, "a Got it button exists in the coach panel")
    if button != null:
        button.pressed.emit()
    expect(not scene.coach_panel.visible, "Got it hides the coach panel")
    expect(Coach.load_step() == 4, "Got it saves step 4")

    scene.queue_free()
    await process_frame
    _clean()


func _run() -> void:
    _clean()
    _pure_checks()
    await _walkthrough()
    await _got_it_button()
    _clean()
    print("coach checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
