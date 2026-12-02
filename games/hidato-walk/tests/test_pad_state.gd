extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Display = preload("res://scripts/display.gd")

const CLEAN_FILES: Array = [
    "user://hidato_walk_v1.json", "user://hidato_walk_v1.json.tmp", "user://hidato_walk_v1.json.bak",
    "user://daily_board.json", "user://settings.json", "user://hints.json",
]

var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _cleanup() -> void:
    for path in CLEAN_FILES:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _cleanup()
    # Pure checks.
    var board: Dictionary = Factory.make(0)
    var givens_set: Dictionary = {}
    for clue in board["givens"]:
        givens_set[int(clue[0])] = true
    expect(Rules.placed_numbers(Rules.blank(board)) == givens_set,
        "placed_numbers on a blank board gives exactly the givens")
    expect(Rules.placed_numbers([0, 0, 0]).is_empty(), "placed_numbers ignores empty cells")
    expect(Rules.placed_numbers([3, 0, 3]) == {3: true}, "placed_numbers collapses repeats")

    # Scene checks.
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    var total: int = Rules.cell_count(app.level)
    var givens: int = app.level["givens"].size()
    expect(app.pad_buttons.size() == total, "keypad has one button per number")
    expect(app.pad_placed_count() == givens, "keypad starts with the givens marked as placed")
    var all_enabled: bool = true
    for button in app.pad_buttons:
        if button.disabled:
            all_enabled = false
    expect(all_enabled, "keypad buttons stay enabled while placed")

    var first: int = Rules.blank(app.level).find(0)
    var answer: Array = Factory.reference_solution(0)
    app._select(first)
    app._enter(int(answer[first]))
    expect(app.pad_placed_count() == givens + 1, "entering a number marks its key as placed")
    var key: Button = app.pad_buttons[int(answer[first]) - 1]
    expect(key.accessibility_description == "Already on the board",
        "placed key has the already-on-board description")
    app._undo()
    expect(app.pad_placed_count() == givens, "undo unmarks the key")
    expect(app.pad_buttons[int(answer[first]) - 1].accessibility_description == "",
        "undone key drops the placed description")

    app._select(first)
    app._enter(int(answer[first]))
    app._enter(0)
    expect(app.pad_placed_count() == givens, "erase unmarks the key")

    app._restart()
    expect(app.pad_placed_count() == givens, "restart leaves only the givens marked")
    app._hint()
    app._hint()
    expect(app.pad_placed_count() == givens + 1, "second hint press reveals one number and marks it")
    app._restart()
    expect(app.pad_placed_count() == givens, "restart after hint returns to the givens")

    expect(Display.ratio(app.INK, app.SURFACE) >= 4.5, "placed key ink on surface meets 4.5:1 contrast")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Pad state: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
