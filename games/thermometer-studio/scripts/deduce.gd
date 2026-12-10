extends RefCounted
## G3 deduction trace: pure bound propagation over the eight row and column totals.
## Each tube keeps candidate fill levels (0 empty, 1 bulb, 2 bulb and tip). A level is
## ruled out when, even with every other tube at its most or least liquid candidate,
## the line total could not be met. No guessing and no backtracking.

static func trace(level: Dictionary) -> Dictionary:
    var tubes: Array = level["tubes"]
    var targets: Array = []
    targets.append_array(level["rows"])
    targets.append_array(level["cols"])
    var candidates: Array = []
    var steps: Array = []
    for _t in range(tubes.size()):
        candidates.append([0, 1, 2])
    var changed: bool = true
    while changed:
        changed = false
        for line in range(8):
            if _prune_line(tubes, targets, candidates, line, steps):
                changed = true
    return _result(candidates, steps)

static func reason(step: Dictionary) -> String:
    var label: String = "Row" if step["kind"] == "row" else "Column"
    return "%s %d rules out level %d for thermometer %d" % [
        label, int(step["index"]) + 1, int(step["removed"]), int(step["tube"]) + 1]

static func _result(candidates: Array, steps: Array) -> Dictionary:
    var entries: Array = []
    var solved: bool = true
    for options in candidates:
        if options.size() == 1:
            entries.append(int(options[0]))
        else:
            entries.append(-1)
            solved = false
    return {"solved": solved, "entries": entries, "steps": steps}

static func _prune_line(tubes: Array, targets: Array, candidates: Array, line: int, steps: Array) -> bool:
    var changed: bool = false
    var target: int = int(targets[line])
    for t in range(tubes.size()):
        if _contrib(tubes[t], 2, line) == 0:
            continue
        for v in candidates[t].duplicate():
            var bounds: Vector2i = _others_bounds(tubes, candidates, line, t)
            var amount: int = _contrib(tubes[t], int(v), line)
            if amount + bounds.x > target or amount + bounds.y < target:
                candidates[t].erase(v)
                steps.append(_step(t, int(v), line))
                changed = true
    return changed

static func _step(tube: int, removed: int, line: int) -> Dictionary:
    return {"tube": tube, "removed": removed, "line": line,
        "kind": "row" if line < 4 else "column", "index": line % 4}

## Smallest and largest total the tubes other than `skip` can put on the line.
static func _others_bounds(tubes: Array, candidates: Array, line: int, skip: int) -> Vector2i:
    var low: int = 0
    var high: int = 0
    for u in range(tubes.size()):
        if u == skip:
            continue
        var span: Vector2i = _tube_span(tubes[u], candidates[u], line)
        low += span.x
        high += span.y
    return Vector2i(low, high)

static func _tube_span(tube: Array, options: Array, line: int) -> Vector2i:
    if options.is_empty():
        return Vector2i.ZERO
    var low: int = 999
    var high: int = -1
    for v in options:
        var amount: int = _contrib(tube, int(v), line)
        low = mini(low, amount)
        high = maxi(high, amount)
    return Vector2i(low, high)

## Liquid a tube at fill level `fill` puts on a line: bulb counts at 1, tip at 2.
static func _contrib(tube: Array, fill: int, line: int) -> int:
    var amount: int = 0
    for pos in range(fill):
        var cell: int = int(tube[pos])
        if line < 4 and int(cell / 4) == line:
            amount += 1
        elif line >= 4 and cell % 4 == line - 4:
            amount += 1
    return amount
