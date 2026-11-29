extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const Hints = preload("res://scripts/hints.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _reference_entries(level: Dictionary, index: int) -> Array:
    var answer: Array = Rules.empty_entries(level)
    for record in Factory.reference_answer(index):
        answer[int(record[0]) * int(level["size"]) + int(record[1])] = int(record[2])
    return answer


func _initialize() -> void:
    var forced_only: int = 0
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var reference: Array = _reference_entries(level, i)

        # a) From an empty board the first hint is forced or narrow, on an open square.
        var empty: Array = Rules.empty_entries(level)
        var first_step: Dictionary = Hints.next_step(level, empty)
        expect(first_step["kind"] == "forced" or first_step["kind"] == "narrow",
            "board %d first hint is forced or narrow" % i)
        expect(Rules.open_cell(level, int(first_step["cell"])),
            "board %d first hint names an open square" % i)
        if first_step["kind"] == "forced":
            expect(int(first_step["digit"]) == int(reference[int(first_step["cell"])]),
                "board %d forced digit matches reference answer" % i)

        # b) Hint-driven solve. Only correct digits are ever placed.
        var entries: Array = empty.duplicate()
        var used_narrow: bool = false
        var solved: bool = false
        for _iteration in range(200):
            var before: Array = entries.duplicate()
            var step: Dictionary = Hints.next_step(level, entries)
            expect(entries == before, "board %d next_step leaves entries unchanged" % i)
            if step["kind"] == "solved":
                solved = true
                break
            if step["kind"] == "forced":
                var forced_cell: int = int(step["cell"])
                expect(int(step["digit"]) == int(reference[forced_cell]),
                    "board %d forced digit matches reference at cell %d" % [i, forced_cell])
                entries[forced_cell] = int(step["digit"])
            elif step["kind"] == "narrow":
                used_narrow = true
                var narrow_cell: int = int(step["cell"])
                entries[narrow_cell] = int(reference[narrow_cell])
            else:
                expect(false, "board %d hint loop got unexpected kind %s" % [i, str(step["kind"])])
                break
        expect(solved, "board %d hint-driven solve completes" % i)
        expect(Rules.complete(level, entries), "board %d hint-driven entries are complete" % i)
        if not used_narrow:
            forced_only += 1

    print("Boards solvable with forced hints only: %d of %d" % [forced_only, Factory.COUNT])

    # c) A repeated digit on board 0 gives a conflict hint on a square inside a conflicting run.
    var level0: Dictionary = Factory.make(0)
    var wrong: Array = Rules.empty_entries(level0)
    var run0: Dictionary = level0["runs"][0]
    wrong[int(run0["cells"][0])] = 1
    wrong[int(run0["cells"][1])] = 1
    var wrong_before: Array = wrong.duplicate()
    var conflict_step: Dictionary = Hints.next_step(level0, wrong)
    expect(conflict_step["kind"] == "conflict", "repeated digit gives a conflict hint")
    var inside_conflict: bool = false
    for run_index in Rules.conflicts(level0, wrong):
        if level0["runs"][run_index]["cells"].has(int(conflict_step["cell"])):
            inside_conflict = true
    expect(inside_conflict, "conflict hint names a square inside a conflicting run")
    expect(conflict_step["text"].begins_with("Start here: "), "conflict hint opens with a start-here cue")
    expect(wrong == wrong_before, "conflict hint leaves entries unchanged")

    # d) A solved board says so and names no square.
    var solved_step: Dictionary = Hints.next_step(level0, _reference_entries(level0, 0))
    expect(solved_step["kind"] == "solved", "solved board returns kind solved")
    expect(int(solved_step["cell"]) == -1 and int(solved_step["digit"]) == 0,
        "solved hint names no square or digit")
    expect(solved_step["text"] == "The board is already solved.", "solved hint text is calm and exact")

    # e) Explicit no-mutation check on the empty board of board 0.
    var untouched: Array = Rules.empty_entries(level0)
    var snapshot: Array = untouched.duplicate()
    Hints.next_step(level0, untouched)
    expect(untouched == snapshot, "next_step never mutates the entries it receives")

    print("Kakuro hints: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
