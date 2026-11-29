extends SceneTree
## Level set: at least 50 rounds, each with one structural outlier, a solvable
## reference answer, unique titles and unique data.

const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var seen: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(Factory.valid(board), "level %d has exactly one different bloom" % (i + 1))
        var state: Dictionary = Progress.fresh()
        Progress.set_round(state, i)
        var pick: Dictionary = Progress.choose(state, int(board["answer"]))
        expect(pick["accepted"] and pick["correct"] and state["solved"],
            "level %d reference answer is accepted as solved" % (i + 1))
        expect(not names.has(board["name"]), "level %d title is unique" % (i + 1))
        names[board["name"]] = true
        var key: String = str(board["count"]) + str(board["cards"]) + str(board["answer"])
        expect(not seen.has(key), "level %d data is unique" % (i + 1))
        seen[key] = true
    print("Odd Bloom levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
