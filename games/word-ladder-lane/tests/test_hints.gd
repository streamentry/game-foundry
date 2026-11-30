extends SceneTree
## Word Ladder hints: every level can be finished by reveals alone, each reveal is a
## card the ladder can still finish with, a dead-end step is pointed out without
## changing the board, and the real scene's Hint button nudges first, reveals second,
## and the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## True when some sequence of offered cards finishes the ladder from `entries`.
func _completable(level: Dictionary, entries: Array) -> bool:
    if Rules.complete(level, entries):
        return true
    var pos: int = entries.find(0)
    if pos < 0:
        return false
    for option in Rules.options(level, entries):
        var after: Array = entries.duplicate()
        after[pos] = option
        if _completable(level, after):
            return true
    return false


func _expect_dead_end(level: Dictionary, entries: Array, step: int) -> void:
    var before: Array = entries.duplicate()
    var hint := Hints.next_hint(level, entries)
    expect(hint["kind"] == "mistake" and hint["cells"] == [step] and not str(hint["text"]).is_empty(),
        "level %d: dead-end step %d is pointed out" % [int(level["moves"]), step + 1])
    expect(entries == before, "pointing out a dead end changes nothing")


func _run() -> void:
    _clean()
    # Pure: reveals alone finish every level, each one a card that still works.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var entries := Rules.blank(level)
        var steps := 0
        var ok := true
        while steps < int(level["moves"]):
            var hint := Hints.next_hint(level, entries)
            if hint["kind"] != "reveal":
                ok = false
                break
            var card := int(hint["value"])
            var after: Array = entries.duplicate()
            after[steps] = card
            if not Rules.options(level, entries).has(card) or not _completable(level, after) \
                    or hint["cells"] != [steps] or str(hint["text"]).is_empty() \
                    or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries = after
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: reveals alone finish it" % (index + 1))
        expect(steps <= int(level["moves"]), "level %d: reveals (%d) within the step budget" % [index + 1, steps])

    # Pure: dead-end steps are pointed out at the rung that breaks the ladder.
    var dead_ends := 0
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var blank := Rules.blank(level)
        for first in Rules.options(level, blank):
            var one: Array = blank.duplicate()
            one[0] = first
            if not _completable(level, one):
                dead_ends += 1
                _expect_dead_end(level, one, 0)
                continue
            for second in Rules.options(level, one):
                var two: Array = one.duplicate()
                two[1] = second
                if not _completable(level, two):
                    dead_ends += 1
                    _expect_dead_end(level, two, 1)
    expect(dead_ends > 0, "some levels have dead-end steps to check (%d)" % dead_ends)

    # Scene: dead end, nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(buttons.size() == 1, "one Hint button")
    if buttons.size() == 1:
        var hint_button: Button = buttons[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")

        var wrong := -1
        for option in Rules.options(scene.level, scene.state["entries"]):
            var probe: Array = Rules.blank(scene.level)
            probe[0] = option
            if not _completable(scene.level, probe):
                wrong = option
                break
        if wrong > 0:
            scene._choose(wrong)
            var kept: Array = scene.state["entries"].duplicate()
            hint_button.pressed.emit()
            expect(scene.state["entries"] == kept, "a dead end is pointed out without changing the board")
            expect(scene.status_label.text.begins_with("STEP 1 does not work"), "the dead-end message names STEP 1")
            scene._undo()

        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.status_label.text.begins_with("Look at STEP 1"), "first press names the letter to change")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one step")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(20):
            if Rules.complete(scene.level, scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.level, scene.state["entries"]), "pressing Hint can finish the board")
        expect(scene.status_label.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
