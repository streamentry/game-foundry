extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## legal slides, each made through the tap path and undone through the Undo button,
## with the board and the undo depth compared after every undo.
##
## A slide that solves the board also records progress (the next board unlocks).
## Undo takes back the board, never progress that was earned, so for those slides
## the unlocked count is checked not to fall instead of being compared as equal.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
const SCRAMBLE_MAX := 6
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
    Milestones.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## The board and the undo depth: everything a slide changes apart from progress.
func _board_snapshot(scene: Node) -> String:
    return JSON.stringify({"level": scene.state["level"], "entries": scene.state["entries"],
        "history": scene.history.size()})


## A random legal slide: one of the tiles beside the empty space.
func _random_slide(scene: Node, rng: RandomNumberGenerator) -> int:
    var entries: Array = scene.state["entries"]
    var blank: int = entries.find(0)
    var options: Array = []
    for p in range(9):
        if Rules.adjacent(p, blank):
            options.append(p)
    return int(options[rng.randi_range(0, options.size() - 1)])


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
    var solving := 0
    var mismatches := 0
    while moves < MOVES:
        # A new board, moved a few random slides in so the starting positions vary.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        if rng.randi_range(0, 1) == 0:
            # One slide from solved, so one of the random slides solves the board.
            scene.state["entries"] = Rules.moved(Rules.GOAL, 5)
            scene._refresh()
        else:
            for k in range(rng.randi_range(0, SCRAMBLE_MAX)):
                scene._tap(_random_slide(scene, rng))

        for step in range(MOVES_PER_BOARD):
            var before: String = _board_snapshot(scene)
            var unlocked_before: int = int(scene.state["unlocked"])
            scene._tap(_random_slide(scene, rng))
            var solved_now: bool = Rules.complete(scene.level, scene.state["entries"])
            if solved_now:
                solving += 1
            if _board_snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()

            var restored: bool = _board_snapshot(scene) == before
            var unlocked_ok: bool = int(scene.state["unlocked"]) >= unlocked_before \
                if solved_now else int(scene.state["unlocked"]) == unlocked_before
            if not restored or not unlocked_ok:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a slide (solved %s)" % [board + 1, str(solved_now)])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random slides were made and undone" % moves)
    expect(changed == MOVES, "every random slide changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact board every time (%d mismatches)" % mismatches)
    expect(solving >= MOVES / 10, "solving slides were undone too (%d)" % solving)
    print("Sliding Tiles undo fuzz: %d slides were solving slides" % solving)

    scene.queue_free()
    await process_frame
    _clean()
    print("Sliding Tiles undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
