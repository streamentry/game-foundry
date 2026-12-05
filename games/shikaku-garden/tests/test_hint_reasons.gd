extends SceneTree
## Hint reasons: every reveal says why its number is the next step, teaches that
## reason without giving the rectangle's corners, and hints alone still finish
## every garden.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
const Hints = preload("res://scripts/hints.gd")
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
        push_error("hint reasons watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var reasons := {"forced": 0, "only_one": 0, "strip": 0, "fewest": 0}
    var gardens := 0
    var total_steps := 0
    var total_clues := 0
    for index in range(Factory.COUNT):
        var puzzle := Factory.make(index)
        var solution := Factory.solution(index)
        var placed: Array = []
        var steps := 0
        var ok := true
        while steps <= solution.size():
            var hint := Hints.next_hint(puzzle, placed, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or not solution.has(hint["rect"]):
                ok = false
                break
            var reason := str(hint.get("reason", ""))
            if not reasons.has(reason):
                ok = false
                break
            var text := str(hint["text"])
            var rect: Array = hint["rect"]
            var top_left := "row %d, column %d" % [rect[0] + 1, rect[1] + 1]
            var bottom_right := "row %d, column %d" % [rect[0] + rect[2], rect[1] + rect[3]]
            expect(not text.contains(top_left) and not text.contains(bottom_right),
                "garden %d step %d: reason text gives no corner" % [index + 1, steps + 1])
            expect(not text.contains("column"), "garden %d step %d: reason text names no column" % [index + 1, steps + 1])
            expect(text.begins_with("Look at the") and text.ends_with("Tap Hint again to see it."),
                "garden %d step %d: nudge teaches the reason and asks for a second tap" % [index + 1, steps + 1])
            reasons[reason] += 1
            var outcome := Rules.place(puzzle, placed, rect)
            if not outcome["ok"]:
                ok = false
                break
            steps += 1
            if placed.size() != steps:
                ok = false
                break
        expect(ok and Rules.complete(puzzle, placed), "garden %d: hints alone solve it with reasons" % (index + 1))
        expect(steps == puzzle["clues"].size(), "garden %d: one reveal per number (%d)" % [index + 1, steps])
        total_steps += steps
        total_clues += puzzle["clues"].size()
        gardens += 1

    expect(total_steps == total_clues, "steps equal the total number of clues (%d)" % total_clues)
    expect(reasons["forced"] >= 1, "at least one garden yields a forced reason")
    expect(reasons["fewest"] >= 1, "at least one garden yields a fewest reason")
    print("TRACE gardens=%d steps=%d forced=%d only_one=%d strip=%d fewest=%d" % [
        gardens, total_steps, reasons["forced"], reasons["only_one"], reasons["strip"], reasons["fewest"]])
    print("hint reasons checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
