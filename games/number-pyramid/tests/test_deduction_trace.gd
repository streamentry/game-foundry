extends SceneTree
## Number Pyramid deduction trace (QA G3/G8): on every board, hints reveal the
## bottom stones one at a time, each reveal is the true number for an empty stone,
## the first nudge points at a printed clue when one exists, and a wrong number is
## flagged as a mistake without any guessing.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var histogram: Dictionary = {}
    for index in range(Factory.COUNT):
        var label := "board %d" % (index + 1)
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var blank := Rules.blank(level)
        var empty := 0
        var first_stone := -1
        for i in range(4):
            if int(blank[i]) == 0:
                empty += 1
                if first_stone < 0:
                    first_stone = i

        # Mistake first: a wrong number on the first empty stone is flagged, and only that stone.
        if first_stone >= 0:
            var wrong := blank.duplicate()
            wrong[first_stone] = (int(solution[first_stone]) % 9) + 1
            var mistake := Hints.next_hint(level, wrong, solution)
            expect(mistake["kind"] == "mistake", "%s: a wrong bottom number is a mistake" % label)
            expect(mistake["cells"] == [first_stone], "%s: the mistake points at the wrong stone" % label)

        # Reveal trace: one true number per step, at most four steps.
        var entries := blank.duplicate()
        var reveals := 0
        var has_high_clue := false
        for pos in Rules.clues(level):
            if int(pos) >= 4:
                has_high_clue = true
        for step in range(4):
            if Rules.complete(level, entries):
                break
            var hint := Hints.next_hint(level, entries, solution)
            expect(hint["kind"] == "reveal", "%s: step %d gives a reveal" % [label, step + 1])
            if hint["kind"] != "reveal" or hint["cells"].is_empty():
                break
            var cell := int(hint["cells"][0])
            expect(int(entries[cell]) == 0, "%s: revealed stone %d was still empty" % [label, cell + 1])
            expect(int(hint["value"]) == int(solution[cell]), "%s: reveal of stone %d is the true number" % [label, cell + 1])
            if step == 0 and has_high_clue:
                var points_at_clue := false
                for a in hint["area"]:
                    if int(a) >= 4:
                        points_at_clue = true
                expect(points_at_clue, "%s: the first nudge points at a printed clue" % label)
            entries[cell] = int(hint["value"])
            reveals += 1

        expect(Rules.complete(level, entries), "%s: the reveals alone solve the board" % label)
        expect(Hints.next_hint(level, entries, solution)["kind"] == "none", "%s: no hint is left once solved" % label)
        expect(reveals == empty, "%s: one reveal per empty stone (%d of %d)" % [label, reveals, empty])
        histogram[reveals] = int(histogram.get(reveals, 0)) + 1

    var keys: Array = histogram.keys()
    keys.sort()
    var parts: Array = []
    for key in keys:
        parts.append("%d: %d" % [int(key), int(histogram[key])])
    print("DeductionTrace: %d boards, reveals histogram {%s}, checks %d, failures %d" % [
        Factory.COUNT, ", ".join(parts), checks, failures])
    quit(1 if failures > 0 else 0)
