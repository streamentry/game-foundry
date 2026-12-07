extends SceneTree
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _clashing_marks(app) -> Array:
    var out: Array = []
    for i in range(app.marks.size()):
        if app.marks[i].clash:
            out.append(i)
    return out

func _run() -> void:
    DailyBoard.clear_all()
    Coach.clear()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame

    # Two stars in row 1 (cells 0 and 1): exactly those two marks show the clash.
    app._tap(0)
    app._tap(1)
    await process_frame
    expect(_clashing_marks(app) == [0, 1], "two stars in one row mark exactly those two cells")
    expect(app.status_label.text.contains("Two stars share row 1."), "row clash named in the status line")
    expect(app.cells[0].accessibility_name.ends_with(", clashing"), "clashing cell is announced")
    expect(not app.cells[2].accessibility_name.contains("clashing"), "other cells are not announced as clashing")

    # Undo removes the second star; the lone star clashes with nothing.
    app._undo()
    await process_frame
    expect(_clashing_marks(app).is_empty(), "no mark clashes after undo")
    expect(app.marks[0] != null and not app.marks[0].clash, "remaining star is not marked as clashing")

    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    Coach.clear()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("CLASH: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
