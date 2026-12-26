extends SceneTree
## Hints on all 60 Big pyramids: every step's arithmetic is recomputed here, independently of big_rules.gd,
## and each value equals the solution. Mistakes are named first. Correct partial fillings always have a next step.
const Rules = preload("res://scripts/big_rules.gd")
const Factory = preload("res://scripts/big_factory.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261226
    for i in range(Factory.COUNT):
        _board(i, rng)
    _finished_board()
    print("test_big_hints checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## The arithmetic in "numbers", recomputed here from the numbers themselves.
func _arithmetic_holds(step: Dictionary) -> bool:
    var numbers: Array = step["numbers"]
    match str(step["kind"]):
        "add":
            return int(numbers[0]) + int(numbers[1]) == int(numbers[2]) and int(numbers[2]) == int(step["value"])
        "take":
            return int(numbers[0]) - int(numbers[1]) == int(numbers[2]) and int(numbers[2]) == int(step["value"])
        "middle":
            var rest := int(numbers[0]) - int(numbers[1]) - int(numbers[2])
            return rest == int(numbers[3]) and rest == 2 * int(numbers[4]) and int(numbers[4]) == int(step["value"])
    return false


func _board(index: int, rng: RandomNumberGenerator) -> void:
    var level: Dictionary = Factory.make(index)
    var solution: Array = Factory.reference_solution(index)
    var label := "board %d" % (index + 1)
    var steps: Array = Rules.solve(level)["steps"]
    var entries: Array = Rules.blank(level)
    for step in steps:
        var cell := int(step["cell"])
        var hint: Dictionary = Rules.hint(level, entries, solution)
        expect(str(hint["kind"]) == "reveal", "reveal at each step, " + label)
        expect(int(hint["cells"][0]) == cell, "hint points at the step's stone, " + label)
        expect(int(hint["value"]) == int(solution[cell]), "hint value is the solution, " + label)
        expect(_arithmetic_holds(step), "arithmetic checks, %s step %s" % [label, str(step["kind"])])
        expect(str(hint["why"]) == str(hint["text"]) + " " + str(hint["reveal_text"]), "why joins nudge and reveal, " + label)
        expect(Array(hint["area"]).has(cell), "area includes the stone, " + label)
        entries[cell] = int(step["value"])
    expect(Rules.complete(level, entries), "steps finish the board, " + label)
    expect(str(Rules.hint(level, entries, solution)["kind"]) == "none", "no hint left when complete, " + label)
    _mistakes(level, solution, label, rng)
    _partial_fillings(level, steps, label, rng)


## A wrong number on any empty stone is named first, with a mistake hint.
func _mistakes(level: Dictionary, solution: Array, label: String, rng: RandomNumberGenerator) -> void:
    var printed := Rules.clues(level)
    var empty: Array = []
    for i in range(solution.size()):
        if not printed.has(i):
            empty.append(i)
    var cell := int(empty[rng.randi() % empty.size()])
    var entries := Rules.blank(level)
    entries[cell] = int(solution[cell]) % 9 + 1
    var hint: Dictionary = Rules.hint(level, entries, solution)
    expect(str(hint["kind"]) == "mistake" and int(hint["cells"][0]) == cell, "mistake named, " + label)
    expect(str(hint["text"]) == "This number does not fit here. Tap it to choose another.", "mistake text, " + label)


## After any prefix of correct steps, a next step exists until the board is complete.
func _partial_fillings(level: Dictionary, steps: Array, label: String, rng: RandomNumberGenerator) -> void:
    for trial in range(5):
        var keep := rng.randi() % steps.size()
        var entries := Rules.blank(level)
        for k in range(keep):
            entries[int(steps[k]["cell"])] = int(steps[k]["value"])
        var step := Rules.next_step(level, entries)
        expect(not step.is_empty(), "a next step exists after %d correct steps, %s" % [keep, label])
        if not step.is_empty():
            expect(int(step["cell"]) == int(steps[keep]["cell"]), "the next step is the same one, " + label)
    # People fill stones in any order: every correct subset must leave a step as well.
    for trial in range(20):
        var entries := Rules.blank(level)
        var left := 0
        for step in steps:
            if rng.randf() < 0.5:
                entries[int(step["cell"])] = int(step["value"])
            else:
                left += 1
        expect(left == 0 or not Rules.next_step(level, entries).is_empty(), "a next step exists from any correct stones, " + label)


func _finished_board() -> void:
    var level: Dictionary = Factory.make(0)
    var solution: Array = Factory.reference_solution(0)
    var hint: Dictionary = Rules.hint(level, solution, solution)
    expect(str(hint["kind"]) == "none" and str(hint["text"]) == "Every stone is in place.", "finished board says so")
