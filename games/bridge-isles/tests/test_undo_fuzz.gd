extends SceneTree
## Undo returns the exact state (QA checklist G4), on the real scene: 1,000 times,
## start from a random partial answer, make one random legal move through the
## game's island tap path, undo, and expect the full state snapshot to match.
## Each start has at most E - 2 correct bridges, so one move can never solve the
## board and the journey's unlocked count is never touched by this test.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const ROUNDS: int = 1000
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


func _snapshot(scene: Node) -> String:
    return JSON.stringify({
        "level": scene.state["level"],
        "unlocked": scene.state["unlocked"],
        "entries": scene.state["entries"],
        "selected": scene.selected_node,
    })


## A random partial answer with at most E - 2 bridges that match the reference.
func _partial(rng: RandomNumberGenerator, answer: Array) -> Array:
    var entries: Array = []
    for edge in range(answer.size()):
        entries.append(rng.randi_range(0, 2))
    var correct: Array = []
    for edge in range(answer.size()):
        if int(entries[edge]) == int(answer[edge]):
            correct.append(edge)
    while correct.size() > answer.size() - 2:
        var edge: int = correct.pop_back()
        entries[edge] = (int(answer[edge]) + 1 + rng.randi_range(0, 1)) % 3
    return entries


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(3):
        await process_frame

    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var moves_changed: int = 0
    var unlocked_start: int = int(scene.state["unlocked"])
    for round in range(ROUNDS):
        var index: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, index)
        scene.state["entries"] = _partial(rng, Factory.reference_bridges(index))
        scene._load_level()   # clears history and selection, like opening a board
        var before: String = _snapshot(scene)

        var edge_id: int = rng.randi_range(0, scene.level["edges"].size() - 1)
        var pair: Array = scene.level["edges"][edge_id]
        var first: int = int(pair[0])
        var second: int = int(pair[1])
        if rng.randf() < 0.5:
            first = int(pair[1])
            second = int(pair[0])
        var old_value: int = int(scene.state["entries"][edge_id])
        scene._select_island(first)
        scene._select_island(second)
        if int(scene.state["entries"][edge_id]) != (old_value + 1) % 3:
            failures += 1
            push_error("FAIL: round %d: tapping a pair did not cycle its bridge" % round)
        checks += 1
        if _snapshot(scene) != before:
            moves_changed += 1
        scene._undo()
        var after: String = _snapshot(scene)
        expect(after == before, "round %d: undo returns the exact state (before %s, after %s)" % [round, before, after])
        if after != before:
            break

    expect(moves_changed == ROUNDS, "every round made a real move (%d of %d)" % [moves_changed, ROUNDS])
    expect(int(scene.state["unlocked"]) == unlocked_start, "no move in the fuzz changed the unlocked count")

    scene.queue_free()
    await process_frame
    _clean()
    print("Bridge Isles undo fuzz: %d rounds, %d checks, %d failures" % [ROUNDS, checks, failures])
    quit(1 if failures > 0 else 0)


func _clean() -> void:
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
