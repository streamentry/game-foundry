extends SceneTree
## Vowel Garden hints: every phrase can be finished by hints alone, each reveal is one
## correct vowel, a wrong vowel is pointed out without changing the board, an accepted
## alternative word is never called a mistake, and the real scene's Hint button nudges
## first, reveals second, and the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
## Gentle Weather (its lone "_" takes A or I) is board 31 in the breather order.
const GENTLE_WEATHER: int = 48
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
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    # Pure: hints alone finish every level, one reference vowel per reveal.
    var widest := 0
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var steps := 0
        var ok := true
        for word in str(level["pattern"]).split(" ", false):
            widest = maxi(widest, word.count("_"))
        while steps <= solution.size():
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
                    or int(hint["value"]) != int(solution[int(hint["cells"][0])]) \
                    or not hint["area"].has(hint["cells"][0]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[int(hint["cells"][0])] = int(hint["value"])
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
        expect(steps == solution.size(), "level %d: one reveal per vowel (%d)" % [index + 1, steps])
    expect(widest <= 8, "no word has more than 8 blanks (found %d)" % widest)

    # Pure: a vowel no accepted word can hold is pointed out and the board is left alone.
    var level0 := Factory.make(GENTLE_WEATHER)
    var solution0 := Factory.reference_solution(GENTLE_WEATHER)
    var wrong := Rules.blank(level0)
    wrong[0] = 4  # O: no accepted word is a lone "O"
    var before := wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [0], "a vowel no word can hold is pointed out")
    expect(wrong == before, "pointing out a mistake changes nothing")

    # Pure: "I" for the lone underscore is an accepted word, so it is not a mistake.
    var alternative := Rules.blank(level0)
    alternative[0] = 3
    expect(Hints.next_hint(level0, alternative, solution0)["kind"] != "mistake",
        "an accepted alternative vowel is not called a mistake")
    # Hints from that state still finish the phrase, with no mistakes on the way.
    var steps_alt := 0
    while steps_alt <= solution0.size() and not Rules.complete(level0, alternative):
        var step := Hints.next_hint(level0, alternative, solution0)
        if step["kind"] != "reveal":
            break
        alternative[int(step["cells"][0])] = int(step["value"])
        steps_alt += 1
    expect(Rules.complete(level0, alternative), "hints finish from an accepted alternative start")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var button := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(button.size() == 1, "one Hint button")
    if button.size() == 1:
        var hint_button: Button = button[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.feedback.text.begins_with("Look at the "), "first press explains where to look")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one vowel")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(20):
            if Rules.complete(scene.level, scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.level, scene.state["entries"]), "pressing Hint can finish the phrase")
        expect(scene.feedback.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the phrase is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
