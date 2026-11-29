extends SceneTree
## Level-set checks for all One Path boards: count, validity, the reference
## trail accepted by the rules, unique names and no duplicate layouts.

const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    expect(Factory.COUNT >= 50, "level count is at least 50, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var layouts: Dictionary = {}
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var nodes: PackedVector2Array = level["nodes"]
        var label: String = "level %d" % (index + 1)
        expect(nodes.size() >= 2 and nodes.size() <= 8, label + " has 2 to 8 dots (eight letter buttons)")
        expect(Rules.graph_valid(level), label + " is a connected Euler graph")
        var trail: Array = Factory.reference_trail(index)
        expect(Rules.valid_walk(level, trail), label + " reference trail is accepted by the rules")
        var path: Array = []
        for node in trail:
            expect(Rules.attempt(level, path, int(node))["ok"], label + " reference step accepted")
        expect(Rules.complete(level, path), label + " reference trail completes every line")
        expect(String(level["name"]).length() > 0 and String(level["tip"]).length() > 0,
            label + " has a name and tip")
        expect(not names.has(level["name"]), label + " name is unique")
        names[level["name"]] = true
        var layout: String = str(nodes) + str(level["edges"])
        expect(not layouts.has(layout), label + " is not a duplicate of an earlier level")
        layouts[layout] = true
    print("One Path levels: checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
