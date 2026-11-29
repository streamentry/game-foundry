extends RefCounted
## Pure next-step hints. A hint names one square and one reason. It never reads a
## reference answer and never edits the entries it is given.

const Rules = preload("res://scripts/kakuro_rules.gd")


static func next_step(level: Dictionary, entries: Array) -> Dictionary:
    if Rules.complete(level, entries):
        return _step("solved", -1, 0, "The board is already solved.")
    var conflicting: Array = Rules.conflicts(level, entries)
    if not conflicting.is_empty():
        return _conflict_step(level, entries, level["runs"][conflicting[0]])
    var forced: Dictionary = _first_forced(level, entries)
    if not forced.is_empty():
        return forced
    var only: Dictionary = _only_place_step(level, entries)
    if not only.is_empty():
        return only
    return _narrow_step(level, entries)


static func _step(kind: String, cell: int, digit: int, text: String) -> Dictionary:
    return {"kind": kind, "cell": cell, "digit": digit, "text": text}


static func _direction_word(run: Dictionary) -> String:
    return "Across" if str(run["direction"]) == "A" else "Down"


## "row R" for an across run, "column C" for a down run, both 1-based.
static func _place(run: Dictionary, size: int) -> String:
    var first: int = int(run["cells"][0])
    if str(run["direction"]) == "A":
        return "row %d" % (int(first / size) + 1)
    return "column %d" % (first % size + 1)


static func _join(values: Array, separator: String) -> String:
    var parts: PackedStringArray = []
    for value in values:
        parts.append(str(value))
    return separator.join(parts)


## "3 or 5", "2, 4 or 7".
static func _or_list(values: Array) -> String:
    if values.size() <= 1:
        return _join(values, ", ")
    var head: Array = values.slice(0, values.size() - 1)
    return "%s or %s" % [_join(head, ", "), str(values[values.size() - 1])]


static func _is_empty_open(level: Dictionary, entries: Array, index: int) -> bool:
    return Rules.open_cell(level, index) and int(entries[index]) == 0


static func _conflict_step(level: Dictionary, entries: Array, run: Dictionary) -> Dictionary:
    var cell: int = int(run["cells"][0])
    for index in run["cells"]:
        if int(entries[int(index)]) != 0:
            cell = int(index)
            break
    var text: String = "Start here: %s %d in %s cannot be completed as it stands. Change or erase one of its digits." % [
        _direction_word(run), int(run["target"]), _place(run, int(level["size"]))]
    return _step("conflict", cell, 0, text)


static func _first_forced(level: Dictionary, entries: Array) -> Dictionary:
    for index in range(entries.size()):
        if not _is_empty_open(level, entries, index):
            continue
        var options: Dictionary = Rules.candidates(level, entries, index)
        var both: Array = options["both"]
        if both.size() == 1:
            return _step("forced", index, int(both[0]), _forced_text(level, index, options))
    return {}


## "Only place": a run must contain digit d, and only one empty square of that run can hold d.
static func _only_place_step(level: Dictionary, entries: Array) -> Dictionary:
    for run in level["runs"]:
        for digit in range(1, 10):
            var step: Dictionary = _only_place_for_run(level, entries, run, digit)
            if not step.is_empty():
                return step
    return {}


static func _only_place_for_run(level: Dictionary, entries: Array, run: Dictionary, digit: int) -> Dictionary:
    var placed: Dictionary = {}
    var sum_placed: int = 0
    var blanks: int = 0
    var holders: Array = []
    for index in run["cells"]:
        var cell: int = int(index)
        var value: int = int(entries[cell])
        if value != 0:
            placed[value] = true
            sum_placed += value
        else:
            blanks += 1
            var both: Array = Rules.candidates(level, entries, cell)["both"]
            if both.has(digit):
                holders.append(cell)
    if placed.has(digit) or holders.size() != 1:
        return {}
    # The run needs d when its empty squares cannot reach the target without using d.
    var without: Dictionary = placed.duplicate()
    without[digit] = true
    if Rules._can_fill(blanks, int(run["target"]) - sum_placed, without):
        return {}
    var article: String = "an" if digit == 8 else "a"
    var text: String = "%s %d in %s needs %s %d, and this is the only square in that run where %d fits both sums." % [
        _direction_word(run), int(run["target"]), _place(run, int(level["size"])), article, digit, digit]
    return _step("forced", int(holders[0]), digit, text)


static func _forced_text(level: Dictionary, index: int, options: Dictionary) -> String:
    var size: int = int(level["size"])
    var crossing: Dictionary = Rules.intersecting(level, index)
    var across_run: Dictionary = crossing["across"]
    var down_run: Dictionary = crossing["down"]
    var across_options: Array = options["across"]
    var down_options: Array = options["down"]
    if across_options.size() == 1:
        return "%s %d in %s leaves only one digit for this square. Look at which numbers its sum allows." % [
            _direction_word(across_run), int(across_run["target"]), _place(across_run, size)]
    if down_options.size() == 1:
        return "%s %d in %s leaves only one digit for this square. Look at which numbers its sum allows." % [
            _direction_word(down_run), int(down_run["target"]), _place(down_run, size)]
    return "Across %d allows %s; Down %d allows %s. Only one digit is in both lists." % [
        int(across_run["target"]), _join(across_options, ", "),
        int(down_run["target"]), _join(down_options, ", ")]


static func _narrow_step(level: Dictionary, entries: Array) -> Dictionary:
    var best: int = -1
    var best_options: Array = []
    for index in range(entries.size()):
        if not _is_empty_open(level, entries, index):
            continue
        var both: Array = Rules.candidates(level, entries, index)["both"]
        if best < 0 or both.size() < best_options.size():
            best = index
            best_options = both
    if best < 0:
        return _step("none", -1, 0, "No empty square is left to hint at.")
    if best_options.is_empty():
        return _step("narrow", best, 0,
            "No square is forced yet. This one fits no digit under both sums, so a digit already placed in its runs is probably wrong. Check the digits in its across and down runs.")
    return _step("narrow", best, 0,
        "No square is forced yet. This one has the fewest choices: %s. Try each in your head against both sums." % _or_list(best_options))
