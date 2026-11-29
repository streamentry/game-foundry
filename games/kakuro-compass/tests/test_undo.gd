extends SceneTree
## Undo stack: pure helper checks, a seeded 1000-step scene stress test against an
## independent model, and restart-then-undo behaviour on the real board.
const Rules = preload("res://scripts/kakuro_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const UndoStack = preload("res://scripts/undo_stack.gd")
const SEED: int = 20261129
const OPS: int = 1000
const CAP: int = 50
const MAX_REPORTED: int = 10
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= MAX_REPORTED:
            push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

func _new_app():
    _cleanup()
    var scene: PackedScene = load("res://scenes/main.tscn")
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    app.motion.reduced_motion = true
    return app

func _free_app(app) -> void:
    app.queue_free()
    await process_frame

func _open_ids(app) -> Array:
    var size: int = int(app.level["size"])
    var ids: Array = []
    for index in range(size * size):
        if Rules.open_cell(app.level, index):
            ids.append(index)
    return ids

func _model_empty(open_ids: Array, total: int) -> Array:
    var result: Array = []
    for index in range(total):
        result.append(-1)
    for index in open_ids:
        result[index] = 0
    return result

func _model_has_digits(model: Array, open_ids: Array) -> bool:
    for index in open_ids:
        if int(model[index]) != 0:
            return true
    return false

func _first_changed(open_ids: Array, before: Array, after: Array) -> int:
    for index in open_ids:
        if int(before[index]) != int(after[index]):
            return index
    return -1

func _pure_checks() -> void:
    var history: Array = []
    for value in range(60):
        UndoStack.push(history, [value])
    expect(history.size() == CAP, "undo stack keeps at most 50 snapshots")
    expect(history[0] == [10], "undo stack drops the oldest snapshots first")
    expect(history[CAP - 1] == [59], "undo stack keeps the newest snapshot")
    var source: Array = [1, 2]
    UndoStack.push(history, source)
    source[0] = 9
    expect(history[CAP - 1] == [1, 2], "undo snapshots are copies, not references")
    var empty: Array = []
    expect(UndoStack.pop(empty) == [], "pop on an empty history returns []")
    var popped: Array = UndoStack.pop(history)
    expect(popped == [1, 2] and history.size() == CAP - 1, "pop returns and removes the newest snapshot")

func _stress(app) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = SEED
    var open_ids: Array = _open_ids(app)
    var total: int = int(app.level["size"]) * int(app.level["size"])
    var model: Array = app.state["entries"].duplicate()
    var model_history: Array = []
    var max_history: int = 0
    for step in range(OPS):
        var roll: int = rng.randi_range(0, 9)
        if roll <= 5:
            var cell: int = open_ids[rng.randi_range(0, open_ids.size() - 1)]
            var digit: int = rng.randi_range(0, 9)
            app._select(cell)
            app._enter(digit)
            if int(model[cell]) != digit:
                model_history.append(model.duplicate())
                if model_history.size() > CAP:
                    model_history.pop_front()
                model[cell] = digit
        elif roll <= 7:
            if _model_has_digits(model, open_ids):
                model_history.append(model.duplicate())
                if model_history.size() > CAP:
                    model_history.pop_front()
            model = _model_empty(open_ids, total)
            app._restart()
        else:
            var before: Array = model.duplicate()
            if not model_history.is_empty():
                model = model_history.pop_back()
            app._undo()
            var changed: int = _first_changed(open_ids, before, model)
            if changed >= 0:
                expect(app.selected == changed,
                    "step %d: undo selects the first changed open cell" % step)
        max_history = maxi(max_history, model_history.size())
        expect(app.state["entries"] == model, "step %d: entries match the model" % step)
        expect(app.history.size() == model_history.size(),
            "step %d: undo history size matches the model" % step)
    expect(max_history == CAP, "stress run reaches the 50-step undo cap")

func _restart_undo_checks(app) -> void:
    app._restart()
    var history_before: int = app.history.size()
    app._restart()
    expect(app.history.size() == history_before, "restart on an empty board adds no undo step")
    var open_ids: Array = _open_ids(app)
    for k in range(3):
        app._select(open_ids[k])
        app._enter(k + 1)
    var before: Array = app.state["entries"].duplicate()
    app._restart()
    var cleared: bool = true
    for index in open_ids:
        if int(app.state["entries"][index]) != 0:
            cleared = false
    expect(cleared, "restart empties every open cell")
    expect(app.feedback.text == "Board cleared. Undo brings your digits back.",
        "restart explains that undo brings digits back")
    expect(not app.undo_button.disabled, "restart keeps undo available")
    app._undo()
    expect(app.state["entries"] == before, "undo after restart restores the exact entries")
    expect(app.selected == open_ids[0], "undo after restart selects the first restored cell")
    expect(int(app.state["entries"][app.selected]) != 0, "selected restored cell holds a digit")

func _run() -> void:
    _pure_checks()
    var app = await _new_app()
    _stress(app)
    await _free_app(app)
    app = await _new_app()
    _restart_undo_checks(app)
    await _free_app(app)
    _cleanup()
    print("Kakuro undo: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
