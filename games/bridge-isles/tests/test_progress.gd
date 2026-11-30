extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

func _initialize() -> void:
    _cleanup()
    var state: Dictionary = Progress.fresh()
    var board: Dictionary = Factory.make(0)
    expect(state["level"] == 0 and state["unlocked"] == 1, "first board immediately available")
    expect(not Progress.can_advance(state), "unsolved board remains gated")
    expect(not Progress.update(state, -1, 1), "out of range edit rejected")
    expect(not Progress.update(state, state["entries"].size(), 1), "past end edit rejected")
    expect(Progress.update(state, 0, 1), "place a single bridge")
    expect(Progress.save(state), "atomic local partial save")
    var restored: Dictionary = Progress.load_saved()
    expect(restored["entries"] == state["entries"], "partial entries survive restart")
    var answer: Array = Factory.reference_bridges(0)
    for i in range(answer.size()):
        expect(Progress.update(restored, i, int(answer[i])), "place exact bridge strength")
    expect(Rules.complete(board, restored["entries"]), "full reference solution genuinely wins")
    expect(restored["unlocked"] == 2 and Progress.can_advance(restored), "exactly one new level unlocked")
    expect(Progress.save(restored), "completed board save")
    var replay: Dictionary = Progress.load_saved()
    expect(Rules.complete(board, replay["entries"]), "complete board resumes exactly")
    Progress.set_level(replay, 1)
    expect(replay["level"] == 1 and replay["entries"] == Rules.blank(Factory.make(1)),
        "next level begins with its correct blank state")
    expect(not Progress.can_advance(replay), "new unsolved board remains gated")
    var corrupted: Dictionary = replay.duplicate(true)
    corrupted["level"] = 1.5
    expect(Progress.validated(corrupted)["unlocked"] == 1, "fractional saved index rejected")
    corrupted = replay.duplicate(true)
    corrupted["entries"][0] = 999
    expect(Progress.validated(corrupted)["unlocked"] == 1, "malformed saved entry rejected")
    expect(Progress.VERSION == 1 and Progress.fresh()["version"] == 1, "save format version stays 1")
    expect(Progress.fresh()["solved"] == [], "fresh save has no solved harbors")
    var legacy: Dictionary = {"version": 1, "level": 0, "unlocked": 5,
        "entries": Rules.blank(Factory.make(0))}
    expect(Progress.validated(legacy)["solved"] == [0, 1, 2, 3], "legacy save infers solved harbors from unlocks")
    var junk: Dictionary = {"version": 1, "level": 0, "unlocked": 5,
        "entries": Rules.blank(Factory.make(0)), "solved": "junk"}
    var junk_loaded: Dictionary = Progress.validated(junk)
    expect(junk_loaded["level"] == 0 and junk_loaded["unlocked"] == 5 \
        and junk_loaded["entries"] == Rules.blank(Factory.make(0)),
        "bad solved list keeps the rest of the save")
    expect(junk_loaded["solved"] == [0, 1, 2, 3], "bad solved list is inferred from unlocks")
    var messy: Dictionary = {"version": 1, "level": 0, "unlocked": 1,
        "entries": Rules.blank(Factory.make(0)), "solved": [3, 3, -1, 2.5, 99, 1]}
    expect(Progress.validated(messy)["solved"] == [1, 3], "solved list keeps only unique valid whole indexes")
    var solving: Dictionary = Progress.fresh()
    var reference: Array = Factory.reference_bridges(0)
    for i in range(reference.size()):
        Progress.update(solving, i, int(reference[i]))
    expect(solving["solved"] == [0] and Progress.solved_count(solving) == 1,
        "completing a harbor records it as solved")
    expect(Progress.solved_count(Progress.fresh()) == 0, "fresh save counts zero harbors")
    expect(Progress.milestone_between(9, 10) == 10, "milestone 10 reached")
    expect(Progress.milestone_between(8, 9) == 0, "no milestone between 8 and 9")
    expect(Progress.milestone_between(24, 26) == 25, "milestone 25 reached")
    expect(Progress.milestone_between(0, 60) == 60, "largest milestone wins")
    expect(Progress.milestone_between(10, 10) == 0, "no milestone without progress")
    _cleanup()
    print("bridge-isles progress: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
