extends SceneTree
## No duplicate boards (QA checklist L3). Two boards are the same puzzle when one can
## be turned into the other by a rotation or reflection of the square. Cage ids are
## interchangeable labels, so cages are renamed by order of first appearance. Targets
## and operators are NOT interchangeable: 6× is not 6+. Each board gets a canonical key:
## the smallest key over all eight symmetries. All COUNT keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Where cell i of a 4x4 board goes under symmetry t (the eight rotations and reflections).
func _map(i: int, t: int) -> int:
    var last: int = 3
    var r: int = int(i / 4)
    var c: int = i % 4
    var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return int(maps[t][0]) * 4 + int(maps[t][1])


## Layout of cage membership renamed by first appearance, then each cage's operator,
## target and size in that order.
func _key(cages: Array, t: int) -> String:
    var owner: Array = []
    owner.resize(16)
    for ci in range(cages.size()):
        for cell in cages[ci]["cells"]:
            owner[int(cell)] = ci
    var moved: Array = []
    moved.resize(16)
    for i in range(16):
        moved[_map(i, t)] = owner[i]
    var ids: Dictionary = {}
    var order: Array = []
    for p in range(16):
        var old: int = int(moved[p])
        if not ids.has(old):
            ids[old] = ids.size()
            order.append(old)
    var layout: Array = []
    for p in range(16):
        layout.append(str(ids[int(moved[p])]))
    var meta: Array = []
    for old in order:
        var cage: Dictionary = cages[old]
        meta.append("%s%d/%d" % [str(cage["op"]), int(cage["target"]), cage["cells"].size()])
    return ",".join(layout) + "|" + ";".join(meta)


func _canonical(cages: Array) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _key(cages, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var cages: Array = Factory.make(index)["cages"]
        var key: String = _canonical(cages)
        expect(not keys.has(key), "level %d duplicates level %d under rotation, reflection or relabel"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())

    # Sanity: a rotated copy has the same key, and a changed target is a different board.
    var sample: Array = Factory.make(0)["cages"]
    var rotated: Array = []
    for cage in sample:
        var moved_cells: Array = []
        for cell in cage["cells"]:
            moved_cells.append(_map(int(cell), 1))
        rotated.append({"cells": moved_cells, "op": cage["op"], "target": cage["target"]})
    expect(_canonical(rotated) == _canonical(sample), "a rotated board has the same canonical key")
    var retargeted: Array = sample.duplicate(true)
    retargeted[0]["target"] = int(retargeted[0]["target"]) + 1
    expect(_canonical(retargeted) != _canonical(sample), "a changed target is a different board")

    print("cage-hearth level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
