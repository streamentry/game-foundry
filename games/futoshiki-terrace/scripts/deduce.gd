extends RefCounted
## Pure, human-style deduction for Futoshiki Terrace. No guessing, no randomness.
## Techniques, checked in this order: only_digit, only_place_row, only_place_column,
## then trial: "if this square held d, following only the three forced steps above
## leaves some square or line with no number", so d is ruled out there. A trial is one
## hypothesis followed by forced steps only; it never branches into a second guess.

const Rules = preload("res://scripts/rules.gd")


static func candidates(level: Dictionary, entries: Array) -> Array:
    var mins: Array = []
    var maxs: Array = []
    for i in range(16):
        var value: int = int(entries[i])
        mins.append(value if value != 0 else 1)
        maxs.append(value if value != 0 else 4)
    var options: Array = []
    var changed: bool = true
    while changed:
        changed = false
        for pair in level["inequalities"]:
            var small: int = int(pair[0])
            var large: int = int(pair[1])
            if str(pair[2]) == ">":
                small = int(pair[1])
                large = int(pair[0])
            if int(mins[large]) < int(mins[small]) + 1:
                mins[large] = int(mins[small]) + 1
                changed = true
            if int(maxs[small]) > int(maxs[large]) - 1:
                maxs[small] = int(maxs[large]) - 1
                changed = true
        options = _options(entries, mins, maxs)
        for i in range(16):
            if int(entries[i]) != 0 or options[i].is_empty():
                continue
            var low: int = int(options[i][0])
            var high: int = int(options[i][options[i].size() - 1])
            if low > int(mins[i]):
                mins[i] = low
                changed = true
            if high < int(maxs[i]):
                maxs[i] = high
                changed = true
    return options


static func next_step(level: Dictionary, entries: Array) -> Dictionary:
    var options: Array = candidates(level, entries)
    var step: Dictionary = _find(entries, options)
    if not step.is_empty() or _full(entries):
        return step
    # Trial: rule out every digit whose forced consequences run out of numbers.
    var ruled_out: Array = []
    for i in range(16):
        if int(entries[i]) != 0:
            continue
        var kept: Array = []
        for digit in options[i]:
            if _contradicts(level, entries, i, int(digit)):
                ruled_out.append([i, int(digit)])
            else:
                kept.append(digit)
        options[i] = kept
    if ruled_out.is_empty():
        return {}
    step = _find(entries, options)
    if step.is_empty():
        return {}
    step["ruled_out_by"] = step["technique"]
    step["technique"] = "trial"
    step["ruled_out"] = ruled_out
    return step


## True when placing `digit` at `cell` and then following only the forced steps
## leaves an empty square with no number, a line digit with no place, or a broken rule.
static func _contradicts(level: Dictionary, entries: Array, cell: int, digit: int) -> bool:
    var values: Array = entries.duplicate()
    values[cell] = digit
    for _guard in range(17):
        if Rules.conflicting(level, values):
            return true
        var options: Array = candidates(level, values)
        if _stuck(values, options):
            return true
        if _full(values):
            return false
        var step: Dictionary = _find(values, options)
        if step.is_empty():
            return false
        values[int(step["cell"])] = int(step["value"])
    return false


static func _full(values: Array) -> bool:
    for value in values:
        if int(value) == 0:
            return false
    return true


## An empty square with no candidate, or a row/column digit with no square left.
static func _stuck(values: Array, options: Array) -> bool:
    for i in range(16):
        if int(values[i]) == 0 and options[i].is_empty():
            return true
    for line in range(4):
        for digit in range(1, 5):
            var row_ok: bool = false
            var col_ok: bool = false
            for k in range(4):
                var r: int = line * 4 + k
                var c: int = k * 4 + line
                if int(values[r]) == digit or (int(values[r]) == 0 and digit in options[r]):
                    row_ok = true
                if int(values[c]) == digit or (int(values[c]) == 0 and digit in options[c]):
                    col_ok = true
            if not row_ok or not col_ok:
                return true
    return false


static func _find(entries: Array, options: Array) -> Dictionary:
    for i in range(16):
        if int(entries[i]) == 0 and options[i].size() == 1:
            return {"technique": "only_digit", "cell": i, "value": int(options[i][0])}
    for row in range(4):
        for digit in range(1, 5):
            var placed: bool = false
            var spots: Array = []
            for col in range(4):
                var cell: int = row * 4 + col
                if int(entries[cell]) == digit:
                    placed = true
                elif int(entries[cell]) == 0 and digit in options[cell]:
                    spots.append(cell)
            if not placed and spots.size() == 1:
                return {"technique": "only_place_row", "cell": int(spots[0]), "value": digit, "line": row}
    for col in range(4):
        for digit in range(1, 5):
            var placed: bool = false
            var spots: Array = []
            for row in range(4):
                var cell: int = row * 4 + col
                if int(entries[cell]) == digit:
                    placed = true
                elif int(entries[cell]) == 0 and digit in options[cell]:
                    spots.append(cell)
            if not placed and spots.size() == 1:
                return {"technique": "only_place_column", "cell": int(spots[0]), "value": digit, "line": col}
    return {}


static func trace(level: Dictionary) -> Dictionary:
    var entries: Array = Rules.blank(level)
    var steps: Array = []
    var counts: Dictionary = {"only_digit": 0, "only_place_row": 0, "only_place_column": 0, "trial": 0}
    while true:
        var step: Dictionary = next_step(level, entries)
        if step.is_empty():
            break
        entries[int(step["cell"])] = int(step["value"])
        steps.append(step)
        counts[step["technique"]] = int(counts[step["technique"]]) + 1
    return {"solved": Rules.complete(level, entries), "steps": steps, "entries": entries, "counts": counts}


static func _options(entries: Array, mins: Array, maxs: Array) -> Array:
    var result: Array = []
    for i in range(16):
        var value: int = int(entries[i])
        var digits: Array = []
        if value != 0:
            digits.append(value)
        else:
            for digit in range(int(mins[i]), int(maxs[i]) + 1):
                if not _used(entries, i, digit):
                    digits.append(digit)
        result.append(digits)
    return result


static func _used(entries: Array, cell: int, digit: int) -> bool:
    var row: int = int(cell / 4)
    var col: int = cell % 4
    for k in range(4):
        if int(entries[row * 4 + k]) == digit or int(entries[k * 4 + col]) == digit:
            return true
    return false
