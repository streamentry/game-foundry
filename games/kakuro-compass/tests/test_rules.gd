extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _direction_word(run: Dictionary) -> String:
    return "Across" if str(run["direction"]) == "A" else "Down"


func _initialize() -> void:
    var fingerprints: Dictionary = {}
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        expect(Rules.valid_level(level), "board %d has well-defined crossing runs" % i)
        var answer: Array = Rules.empty_entries(level)
        for record in Factory.reference_answer(i):
            answer[int(record[0]) * int(level["size"]) + int(record[1])] = int(record[2])
        expect(Rules.complete(level, answer), "board %d reference solves every sum" % i)
        expect(Rules.count_solutions(level, 2) == 1, "board %d has exactly one answer" % i)
        var fingerprint: String = str(level["mask"]) + str(level["runs"])
        expect(not fingerprints.has(fingerprint), "board %d has original clue arrangement" % i)
        fingerprints[fingerprint] = true
        expect(Rules.valid_entries(level, answer), "board %d completed state validates" % i)
        var first: int = -1
        for index in range(answer.size()):
            if Rules.open_cell(level, index):
                first = index
                break
        expect(first >= 0, "board %d contains playable numbers" % i)
        if first >= 0:
            var partial: Array = answer.duplicate()
            partial[first] = 0
            var crossing: Dictionary = Rules.intersecting(level, first)
            var options: Dictionary = Rules.candidates(level, partial, first)
            expect(options["both"].has(answer[first]), "board %d solution digit survives both inspector clues" % i)
            expect(crossing["across"]["direction"] == "A" and crossing["down"]["direction"] == "D",
                "board %d inspector shows both axes" % i)
            expect(not Rules.complete(level, partial), "board %d partial solution not accepted" % i)

    var simple: Dictionary = Factory.make(0)
    var entries: Array = Rules.empty_entries(simple)
    # The first board changed with the board list, so the cell is found from its data: an
    # open square in an across run whose sum is 9 or less. A 9 there leaves no room for the rest.
    var probe := -1
    for index in range(int(simple["size"]) * int(simple["size"])):
        if not Rules.open_cell(simple, index):
            continue
        var across: Dictionary = Rules.intersecting(simple, index)["across"]
        var short_run: bool = (across["cells"] as Array).size() >= 2 and int(across["target"]) < 9
        if short_run:
            probe = index
            break
    expect(probe >= 0, "board 1 has an across run of two or more squares with a sum under 9")
    expect(Rules.open_cell(simple, probe), "probe square is playable")
    expect(not Rules.open_cell(simple, 0), "black cell cannot be edited")
    expect(not Rules.valid_entries(simple, [0, 1]), "wrong-length saved board rejected")
    expect(not Rules.valid_entries(simple, entries + ["bad"]), "invalid saved board rejected")
    expect(Rules.candidates(simple, entries, probe)["both"].size() > 0,
        "initial blank grid has candidate combinations")
    entries[probe] = 9
    expect(not Rules.run_possible(Rules.intersecting(simple, probe)["across"], entries),
        "too-large digit invalidates across sum")
    expect(Rules.status(simple, entries).contains("conflicts"), "invalid run shows explanation")

    # Conflict reasons and locations on board 1 (the first board).
    var blank: Array = Rules.empty_entries(simple)
    expect(Rules.conflict_reason(simple["runs"][0], blank) == "", "blank run has no conflict")
    expect(Rules.conflicts(simple, blank).is_empty(), "blank board lists no conflicting runs")
    var repeat_index: int = -1
    var sum_index: int = -1
    for run_index in range(simple["runs"].size()):
        var candidate: Dictionary = simple["runs"][run_index]
        if candidate["cells"].size() < 2 or str(candidate["direction"]) != "A":
            continue
        if repeat_index < 0:
            repeat_index = run_index
        if sum_index < 0 and int(candidate["target"]) < 17:
            sum_index = run_index
    expect(repeat_index >= 0 and sum_index >= 0, "board 1 has across runs for conflict checks")
    if repeat_index >= 0 and sum_index >= 0:
        var repeat_run: Dictionary = simple["runs"][repeat_index]
        var repeat_entries: Array = Rules.empty_entries(simple)
        repeat_entries[int(repeat_run["cells"][0])] = 1
        repeat_entries[int(repeat_run["cells"][1])] = 1
        expect(Rules.conflict_reason(repeat_run, repeat_entries) == "repeat", "same digit twice reports repeat")
        expect(Rules.conflicts(simple, repeat_entries).has(repeat_index), "repeat run listed as conflicting")
        # status() names the first conflicting run in run order, so check against that run.
        var first_repeat: Dictionary = simple["runs"][Rules.conflicts(simple, repeat_entries)[0]]
        expect(Rules.status(simple, repeat_entries).begins_with("! %s %d in " % [
            _direction_word(first_repeat), int(first_repeat["target"])]),
            "repeat status names the first conflicting run with its sum")

        var sum_run: Dictionary = simple["runs"][sum_index]
        var sum_entries: Array = Rules.empty_entries(simple)
        sum_entries[int(sum_run["cells"][0])] = 9
        sum_entries[int(sum_run["cells"][1])] = 8
        expect(Rules.conflict_reason(sum_run, sum_entries) == "sum", "digits that overshoot report sum")
        expect(Rules.conflicts(simple, sum_entries).has(sum_index), "sum run listed as conflicting")
        var first_sum: Dictionary = simple["runs"][Rules.conflicts(simple, sum_entries)[0]]
        expect(Rules.status(simple, sum_entries).begins_with("! %s %d in " % [
            _direction_word(first_sum), int(first_sum["target"])]),
            "sum status names the first conflicting run with its sum")
    print("Kakuro rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
