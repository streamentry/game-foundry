extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene.
## Pass 1: 1,000 random taps on editable squares, each one undone through the Undo
## button, with the full game state compared after every undo. Starting positions vary
## (a random number of correct squares committed through the real move path, always
## leaving at least two open squares), so no tap in this pass completes a board.
## Pass 2: for 55 journey boards (every second board), all but one editable square are
## committed correctly, the last square is tapped through the real tap path so the
## board completes and unlocks the next board, then Undo restores the entries, the
## unlocked count and the Next button state exactly as they were before that tap.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
const COMPLETING_BOARDS_STEP := 2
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


## Indices of squares the player can change (not fixed clues).
func _editable(level: Dictionary) -> Array:
    var blank: Array = Rules.blank(level)
    var out: Array = []
    for p in range(blank.size()):
        if int(blank[p]) == 0:
            out.append(p)
    return out


## Pass 2: the completing tap and its Undo, on 55 journey boards.
func _run_completing(scene: Node) -> void:
    var tested := 0
    var board := 0
    while board < Factory.COUNT:
        Progress.set_level(scene.state, board)
        scene.state["unlocked"] = board + 1   # the next board is still locked before the solve
        scene._load_level()
        var solution: Array = Factory.reference_solution(board)
        var open: Array = _editable(scene.level)
        var last: int = int(open[open.size() - 1])
        for p in open:
            if int(p) != last:
                scene._set_entry(int(p), int(solution[int(p)]))
        # One real tap on the last square (0 -> 1 -> 2 -> 0) must land on its answer.
        scene.state["entries"][last] = (int(solution[last]) + 2) % 3
        scene._refresh()

        var before_snapshot: String = _snapshot(scene)
        var before_entries: String = JSON.stringify(scene.state["entries"])
        var before_unlocked: int = int(scene.state["unlocked"])
        var before_next_disabled: bool = scene.next_button.disabled
        var before_depth: int = scene.history.size()
        var label: String = "board %d" % (board + 1)

        expect(not Rules.complete(scene.level, scene.state["entries"]), "%s is open before the completing tap" % label)
        expect(before_next_disabled, "%s: Next is disabled before the solve" % label)
        scene._tap(last)
        expect(Rules.complete(scene.level, scene.state["entries"]), "%s is complete after the completing tap" % label)
        if board < Factory.COUNT - 1:
            expect(int(scene.state["unlocked"]) > before_unlocked, "%s: the solve raised unlocked (%d -> %d)" % [label, before_unlocked, int(scene.state["unlocked"])])
        expect(not scene.next_button.disabled, "%s: Next is enabled after the solve" % label)

        scene.undo_button.pressed.emit()
        expect(JSON.stringify(scene.state["entries"]) == before_entries, "%s: undo restored the entries" % label)
        expect(int(scene.state["unlocked"]) == before_unlocked, "%s: undo restored the unlocked count (%d)" % [label, before_unlocked])
        expect(scene.next_button.disabled == before_next_disabled, "%s: undo restored the Next button state" % label)
        expect(scene.history.size() == before_depth, "%s: undo depth is back to %d" % [label, before_depth])
        expect(scene.solve_note == "", "%s: undo of the solve cleared the solve note" % label)
        expect(_snapshot(scene) == before_snapshot, "%s: undo restored the full state" % label)

        tested += 1
        board += COMPLETING_BOARDS_STEP
        if tested % 5 == 0:
            await process_frame
    expect(tested >= 50, "%d completing taps were undone (need at least 50)" % tested)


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
        # New board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var solution: Array = Factory.reference_solution(board)
        var open: Array = _editable(scene.level)
        # Shuffle the editable squares, then commit the first k correct values.
        for i in range(open.size() - 1, 0, -1):
            var j: int = rng.randi_range(0, i)
            var swap: int = open[i]
            open[i] = open[j]
            open[j] = swap
        var commit: int = rng.randi_range(0, open.size() - 2)
        for k in range(commit):
            scene._set_entry(int(open[k]), int(solution[int(open[k])]))

        for step in range(MOVES_PER_BOARD):
            var index: int = int(open[rng.randi_range(0, open.size() - 1)])
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a tap on square %d" % [board + 1, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random taps were made and undone" % moves)
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    await _run_completing(scene)

    scene.queue_free()
    await process_frame
    _clean()
    print("Kuromasu undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
