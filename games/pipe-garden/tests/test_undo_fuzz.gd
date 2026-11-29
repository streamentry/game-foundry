extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps,
## each one undone through the Undo button, with the full game state compared after
## every undo. Each board starts from its puzzle's blank state with a few random taps
## kept. A tap that would finish the board is never chosen: finishing also unlocks the
## next board, and Undo does not re-lock it (known gap, see DESIGN.md).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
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
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state and the undo depth.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "history": scene.history.size()})


## True when turning tile `index` once would complete the board.
func _would_complete(scene: Node, index: int) -> bool:
    var entries: Array = scene.state["entries"].duplicate()
    var steps: int = Rules.orientation_count(str(scene.level["types"][index]))
    entries[index] = (int(entries[index]) % steps) + 1
    return Rules.complete(scene.level, entries)


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var cells: int = int(scene.level["size"]) * int(scene.level["size"])
    var moves := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # A fresh board, with a few random taps kept (never finishing the board).
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        for k in range(rng.randi_range(0, cells - 3)):
            var keep: int = rng.randi_range(0, cells - 1)
            if not _would_complete(scene, keep):
                scene._tap(keep)

        for step in range(MOVES_PER_BOARD):
            var index: int = rng.randi_range(0, cells - 1)
            while _would_complete(scene, index):
                index = rng.randi_range(0, cells - 1)
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a tap on cell %d" % [board + 1, index])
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
    print("Pipe Garden undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
