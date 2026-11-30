extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps
## on editable cells, each undone through the Undo button, with the board, the mode and
## the undo depth compared against a snapshot taken before each tap. Boards vary across
## journey levels and free 4×4 and 6×6 play, with a few random taps already placed
## (kept well under the 100-step undo limit).
const Factory = preload("res://scripts/puzzle_factory.gd")
const Store = preload("res://scripts/progress_store.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")

const MOVES := 1000
const MOVES_PER_BOARD := 40
const MAX_PREFIX := 8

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
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


## Everything one tap can change that undo must bring back: the board, the mode and
## the undo depth. The redo stack is expected to differ after an undo, so it is left out.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({
        "board": scene.board,
        "mode": scene.mode,
        "day": scene.day,
        "level": int(scene.puzzle.get("level", 0)),
        "undo": scene.undo_stack.size(),
    })


## Cell indices (row * size + column) the player can change.
func _editable(scene: Node) -> Array:
    var size: int = int(scene.puzzle["size"])
    var out: Array = []
    for r in range(size):
        for c in range(size):
            if scene.puzzle["givens"][r][c] == -1:
                out.append(r * size + c)
    return out


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var moves := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # A new board: a journey level, or a free 4×4 or 6×6 board.
        var source: int = rng.randi_range(0, 2)
        if source == 0:
            scene._open_level(rng.randi_range(1, Factory.COUNT))
        else:
            scene._open_practice(4 if source == 1 else 6)
        await process_frame

        # A few random taps first, so undo is tested from partly filled boards.
        var prefix: int = rng.randi_range(0, MAX_PREFIX)
        var cells: Array = _editable(scene)
        for k in range(prefix):
            if cells.is_empty():
                break
            scene.cell_buttons[cells[rng.randi_range(0, cells.size() - 1)]].pressed.emit()

        for step in range(MOVES_PER_BOARD):
            var cells_now: Array = _editable(scene)
            if cells_now.is_empty():
                break
            var index: int = cells_now[rng.randi_range(0, cells_now.size() - 1)]
            var before: String = _snapshot(scene)
            scene.cell_buttons[index].pressed.emit()
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore the board after a tap on cell %d" % index)
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random taps were made and undone" % moves)
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Takuzu undo fuzz: %d checks, %d failures, %d taps" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
