extends SceneTree
## Honest-path trace: from a blank board, following Hints.next_hint and placing each
## reveal, every one of the 100 boards must finish within 16 steps. Mistakes never
## appear on this path, each reveal matches the reference solution and is still a
## candidate for its square, and the first hint targets a square with the fewest candidates.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const MAX_STEPS: int = 16
const MIN_FEWEST_BOARDS: int = 90
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        print("FAIL: " + message)


func _initialize() -> void:
    var total_steps := 0
    var forced := 0
    var narrowed := 0
    var fewest_boards := 0
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var entries: Array = Rules.blank(level)
        var label := "board %d (%s)" % [index, level["name"]]
        var first := true
        var steps := 0
        while steps < MAX_STEPS and not Rules.complete(level, entries):
            var fewest := _fewest_empty_candidates(level, entries)
            var hint: Dictionary = Hints.next_hint(level, entries, solution)
            var kind := str(hint["kind"])
            expect(kind != "mistake", "%s: honest path produced a mistake hint" % label)
            if kind != "reveal":
                expect(false, "%s: expected a reveal before completion, got %s" % [label, kind])
                break
            var cell := int(hint["cells"][0])
            var value := int(hint["value"])
            var options := Hints.candidates(level, entries, cell)
            expect(value == int(solution[cell]), "%s step %d: reveal %d at cell %d differs from solution" % [label, steps + 1, value, cell])
            expect(options.has(value), "%s step %d: reveal %d is not a candidate at cell %d" % [label, steps + 1, value, cell])
            if first:
                expect(options.size() == fewest, "%s: first hint cell %d has %d candidates, fewest is %d" % [label, cell, options.size(), fewest])
                if options.size() == fewest:
                    fewest_boards += 1
                first = false
            if options.size() == 1:
                forced += 1
            else:
                narrowed += 1
            entries[cell] = value
            steps += 1
            total_steps += 1
        expect(Rules.complete(level, entries), "%s: not complete after %d steps" % [label, steps])
    expect(total_steps > 0, "trace placed no reveals")
    expect(forced + narrowed == total_steps, "forced + narrowed (%d) != steps (%d)" % [forced + narrowed, total_steps])
    expect(fewest_boards >= MIN_FEWEST_BOARDS, "first hint hit the fewest-candidates square on only %d boards (need %d)" % [fewest_boards, MIN_FEWEST_BOARDS])
    print("TRACE boards=%d steps=%d forced=%d narrowed=%d" % [Factory.COUNT, total_steps, forced, narrowed])
    print("hint trace checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Fewest candidates among empty, non-given squares on the current board.
static func _fewest_empty_candidates(level: Dictionary, entries: Array) -> int:
    var fixed: Array = Rules.blank(level)
    var best := -1
    for i in range(entries.size()):
        if int(fixed[i]) != 0 or int(entries[i]) != 0:
            continue
        var count := Hints.candidates(level, entries, i).size()
        if best < 0 or count < best:
            best = count
    return best
