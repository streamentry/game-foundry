extends SceneTree
## One Path hints: every level can be traced by hints alone, each reveal adds one
## dot that keeps the rest finishable, a line that strands others is pointed out
## without changing the board, and the real scene's Hint button nudges first,
## draws the line second, and the draw can be undone.
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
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
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## First board and move (start dot, next dot) whose line strands other lines, as a
## Hint mistake on that line. Empty when no board has one.
func _find_stranding() -> Dictionary:
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var odd := Rules.odd_vertices(level)
        for s in range(level["nodes"].size()):
            if odd.size() == 2 and not odd.has(s):
                continue
            for edge in level["edges"]:
                var v: int = -1
                if int(edge[0]) == s:
                    v = int(edge[1])
                elif int(edge[1]) == s:
                    v = int(edge[0])
                else:
                    continue
                var hint := Hints.next_hint(level, [s, v])
                if hint["kind"] == "mistake" and hint["edge"] == [s, v]:
                    return {"index": index, "start": s, "next": v}
    return {}


func _run() -> void:
    _clean()
    # Pure: hints alone trace every line of every level. The first reveal places the
    # start dot; after that each reveal draws exactly one line.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var lines: int = level["edges"].size()
        var path: Array = []
        var reveals := 0
        var ok := true
        while reveals <= lines + 1:
            var hint := Hints.next_hint(level, path)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
                    or not hint["area"].has(hint["cells"][0]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            if not Rules.attempt(level, path, int(hint["cells"][0]))["ok"]:
                ok = false
                break
            reveals += 1
        expect(ok and Rules.complete(level, path), "level %d: hints alone trace every line" % (index + 1))
        expect(reveals == lines + 1, "level %d: one reveal per line plus the start dot (%d)" % [index + 1, reveals])

    # Pure: a line that strands other lines is pointed out and the trail is left alone.
    # The first board with such a line is found by search (its dots are not fixed here).
    var strand := _find_stranding()
    expect(not strand.is_empty(), "some board has a line that strands other lines")
    var sidx: int = int(strand.get("index", 0))
    var sstart: int = int(strand.get("start", 0))
    var snext: int = int(strand.get("next", 1))
    var level2 := Factory.make(sidx)
    var trail: Array = []
    expect(Rules.attempt(level2, trail, sstart)["ok"], "start dot accepted on the stranding board")
    expect(Rules.attempt(level2, trail, snext)["ok"], "stranding line is a legal move")
    var before := trail.duplicate()
    var hint := Hints.next_hint(level2, trail)
    expect(hint["kind"] == "mistake", "a stranding line is reported as a mistake")
    expect(hint["edge"] == [sstart, snext], "the mistake points at the stranding line")
    expect(str(hint["text"]).contains("Undo this line"), "the mistake suggests Undo")
    expect(trail == before, "pointing out a mistake changes nothing")

    # Scene: mistake, nudge, reveal, undo, repeated hints, solve note.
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

        # A stranding line on level 3 is the first thing the Hint points at.
        Progress.set_level(scene.state, sidx)
        scene._load_level()
        scene._select_node(sstart)
        scene._select_node(snext)
        var with_mistake: Array = scene.state["path"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["path"] == with_mistake, "a mistake press leaves the trail unchanged")
        expect(scene.status_label.text.begins_with("The line "), "a mistake press names the line")
        hint_button.pressed.emit()
        expect(scene.state["path"] == with_mistake, "a second press on a mistake still changes nothing")
        scene._undo()
        Progress.set_level(scene.state, 0)
        scene._load_level()

        var start: Array = scene.state["path"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["path"] == start, "first press only shows where to start")
        expect(scene.status_label.text.begins_with("Start at dot"), "first press explains where to start")
        hint_button.pressed.emit()
        expect(scene.state["path"].size() == 1, "second press places one dot (the start)")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["path"] == start, "Undo takes the hint back")
        for i in range(60):
            if Rules.complete(scene.graph, scene.state["path"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.graph, scene.state["path"]), "pressing Hint can finish the board")
        expect(scene.status_label.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("One Path hints: checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
