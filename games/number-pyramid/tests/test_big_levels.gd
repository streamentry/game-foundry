extends SceneTree
## All 60 Big pyramids: valid, solved by the three steps, exactly one solution by an independent count,
## no duplicate up to mirror image, difficulty order and the first middle step on board 3.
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
    _all_boards()
    _difficulty_order()
    print("test_big_levels checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _all_boards() -> void:
    expect(Factory.COUNT == 60 and Factory.LEVELS.size() == 60, "sixty boards")
    var seen: Dictionary = {}
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var n := int(level["size"])
        var label := "board %d" % (i + 1)
        expect(n == (5 if i < 30 else 6), "size of " + label)
        expect(Rules.valid_level(level), "valid " + label)
        expect(str(level["id"]) == "big-%d" % (i + 1), "id of " + label)
        var solution: Array = Factory.reference_solution(i)
        expect(Rules.complete(level, solution), "reference solution completes " + label)
        var solved: Dictionary = Rules.solve(level)
        expect(bool(solved["solved"]), "solved by the steps " + label)
        expect(Rules.count_solutions(level) == 1, "exactly one solution " + label)
        var bottom: Array = solution.slice(0, n)
        var reverse := bottom.duplicate()
        reverse.reverse()
        var forward := str(bottom)
        var mirror := str(reverse)
        var key := forward if forward < mirror else mirror
        expect(not seen.has(key), "no duplicate up to mirror " + label)
        seen[key] = true
        expect(not _has_triple(bottom), "no three equal digits in a row " + label)


func _has_triple(bottom: Array) -> bool:
    for k in range(bottom.size() - 2):
        if bottom[k] == bottom[k + 1] and bottom[k] == bottom[k + 2]:
            return true
    return false


func _difficulty_order() -> void:
    var first_middle := -1
    var middles_on_first := 0
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var steps: Array = Rules.solve(level)["steps"]
        var takes := 0
        var middles := 0
        for step in steps:
            takes += 1 if str(step["kind"]) == "take" else 0
            middles += 1 if str(step["kind"]) == "middle" else 0
        if middles > 0 and first_middle < 0:
            first_middle = i + 1
            middles_on_first = middles
        var floor_value := steps.size() + 2 * takes + 5 * middles
        expect(int(level["difficulty"]) >= floor_value, "difficulty covers the steps, board %d" % (i + 1))
        if i == 0:
            expect(middles == 0 and not _has_kind(steps, "middle"), "board 1 uses only add and take")
            expect(Rules.clues(level).size() >= 9, "board 1 prints at least 9 of 15 clues")
    expect(first_middle == 3, "first middle step on board 3, was %d" % first_middle)
    expect(middles_on_first == 1, "board 3 has exactly one middle step")
    _rise_check()
    print("difficulty ", _difficulties())


func _has_kind(steps: Array, kind: String) -> bool:
    for step in steps:
        if str(step["kind"]) == kind:
            return true
    return false


func _difficulties() -> Array:
    var out: Array = []
    for level in Factory.LEVELS:
        out.append(int(level["difficulty"]))
    return out


## No board harder than 1.25 times the hardest of the next five, within a size, except the last board of each size.
func _rise_check() -> void:
    for size_start in [0, 30]:
        for i in range(size_start, size_start + 29):
            var here := int(Factory.LEVELS[i]["difficulty"])
            var ahead := 0
            for j in range(i + 1, mini(i + 6, size_start + 30)):
                ahead = maxi(ahead, int(Factory.LEVELS[j]["difficulty"]))
            expect(float(here) <= 1.25 * float(ahead), "difficulty does not jump at board %d" % (i + 1))
