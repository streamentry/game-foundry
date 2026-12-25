extends RefCounted
## Rules and deduction for the big gardens (any board up to 108 squares).
## A board is {"rows", "cols", "clues": [[row, column, area], ...]}; a rectangle is
## [row, column, height, width]. The solver never guesses, so a board it solves has one answer.
##
## Three rules, easiest first. The hardest one a board needs is its level:
##   ONLY   a number has one rectangle left;
##   REACH  one number alone can reach a square, so it must cover that square;
##   CORE   every rectangle a number has left covers the same squares, so no other may use them.

const ONLY: int = 1
const REACH: int = 2
const CORE: int = 3
## Squares are kept in two bit masks: the largest board has more squares than one int has bits.
const HALF: int = 54


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func covers(rect: Array, row: int, col: int) -> bool:
    return row >= rect[0] and row < rect[0] + rect[2] and col >= rect[1] and col < rect[1] + rect[3]


static func overlaps(a: Array, b: Array) -> bool:
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


static func clues_in(puzzle: Dictionary, rect: Array) -> Array:
    return puzzle["clues"].filter(func(clue: Array) -> bool: return covers(rect, clue[0], clue[1]))


## "" when the rectangle obeys the rules on an empty board, else one plain sentence.
static func check_rect(puzzle: Dictionary, rect: Array) -> String:
    if rect[0] < 0 or rect[1] < 0 or rect[2] < 1 or rect[3] < 1 \
            or rect[0] + rect[2] > int(puzzle["rows"]) or rect[1] + rect[3] > int(puzzle["cols"]):
        return _t("That rectangle does not fit the board.")
    var inside: Array = clues_in(puzzle, rect)
    if inside.is_empty():
        return _t("That area has no number yet. Stretch it to cover one.")
    if inside.size() > 1:
        return _t("That rectangle holds %d numbers. Each one needs exactly one.") % inside.size()
    var area: int = rect[2] * rect[3]
    if area != int(inside[0][2]):
        return _t("That rectangle covers %d squares, but its number is %d.") % [area, int(inside[0][2])]
    return ""


## True when the rectangles obey the rules, do not overlap and cover the whole board.
static func tiles(puzzle: Dictionary, rects: Array) -> bool:
    if rects.size() != puzzle["clues"].size() or not placed_ok(puzzle, rects):
        return false
    var covered: int = 0
    for rect in rects:
        covered += rect[2] * rect[3]
    return covered == int(puzzle["rows"]) * int(puzzle["cols"])


## True when every rectangle obeys the rules and none overlap; the board may be unfinished.
static func placed_ok(puzzle: Dictionary, rects: Array) -> bool:
    for i in range(rects.size()):
        if check_rect(puzzle, rects[i]) != "":
            return false
        for j in range(i):
            if overlaps(rects[i], rects[j]):
                return false
    return true


## [rectangle, low mask, high mask]
static func _candidate(rect: Array, cols: int) -> Array:
    var low: int = 0
    var high: int = 0
    var line: int = (1 << int(rect[3])) - 1
    for row in range(rect[0], rect[0] + rect[2]):
        var first: int = row * cols + int(rect[1])
        if first >= HALF:
            high |= line << (first - HALF)
        else:
            low |= (line << first) & ((1 << HALF) - 1)
            if first + int(rect[3]) > HALF:
                high |= line >> (HALF - first)
    return [rect, low, high]


## Every rectangle of the clue's area that holds only that clue.
static func candidates(puzzle: Dictionary, clue: Array) -> Array:
    var rows: int = puzzle["rows"]
    var cols: int = puzzle["cols"]
    var row: int = clue[0]
    var col: int = clue[1]
    var area: int = clue[2]
    var out: Array = []
    for height in range(1, mini(rows, area) + 1):
        if area % height != 0 or area / height > cols:
            continue
        var width: int = area / height
        for top in range(maxi(0, row - height + 1), mini(row, rows - height) + 1):
            for left in range(maxi(0, col - width + 1), mini(col, cols - width) + 1):
                var rect: Array = [top, left, height, width]
                var alone: bool = true
                for other in puzzle["clues"]:
                    if other != clue and covers(rect, other[0], other[1]):
                        alone = false
                        break
                if alone:
                    out.append(_candidate(rect, cols))
    return out


## What each number can still be, from the rectangles already placed.
## Returns {"options": one candidate list per clue, "rects": the placed rectangle per clue or []}.
static func position(puzzle: Dictionary, placed: Array) -> Dictionary:
    var clues: Array = puzzle["clues"]
    var options: Array = []
    var rects: Array = []
    for clue in clues:
        options.append(candidates(puzzle, clue))
        rects.append([])
    for rect in placed:
        for i in range(clues.size()):
            if covers(rect, clues[i][0], clues[i][1]):
                rects[i] = rect
                options[i] = [_candidate(rect, puzzle["cols"])]
                _strike(options, i, options[i][0][1], options[i][0][2])
    return {"options": options, "rects": rects}


## Squares that only this clue can reach: [low mask, high mask].
static func only_reach(options: Array, which: int) -> Array:
    var low: int = 0
    var high: int = 0
    var other_low: int = 0
    var other_high: int = 0
    for i in range(options.size()):
        for option in options[i]:
            if i == which:
                low |= option[1]
                high |= option[2]
            else:
                other_low |= option[1]
                other_high |= option[2]
    return [low & ~other_low, high & ~other_high]


## Squares that every rectangle in the list covers: [low mask, high mask].
static func core(list: Array) -> Array:
    var low: int = list[0][1]
    var high: int = list[0][2]
    for option in list:
        low &= option[1]
        high &= option[2]
    return [low, high]


## Works the board out from the rectangles already placed. Returns:
##   solved   true when deduction alone finishes the board;
##   rects    the rectangle of each clue in clue order ([] while unknown);
##   hardest  the hardest rule used (0 when none was needed);
##   steps    [{rule, clue (index), cells, rect}] in the order they were found.
## `up_to` stops the solver from using harder rules; `first_rect` stops at the first ONLY step.
static func solve(puzzle: Dictionary, placed: Array = [], up_to: int = CORE, first_rect: bool = false) -> Dictionary:
    var start: Dictionary = position(puzzle, placed)
    var options: Array = start["options"]
    var rects: Array = start["rects"]
    var hardest: int = 0
    var steps: Array = []
    while true:
        var step: Dictionary = _step(puzzle, options, rects, up_to)
        if step.is_empty():
            break
        steps.append(step)
        hardest = maxi(hardest, step["rule"])
        if first_rect and step["rule"] == ONLY:
            break
    var solved: bool = not rects.has([]) and tiles(puzzle, rects)
    return {"solved": solved, "rects": rects, "hardest": hardest, "steps": steps}


## Applies the easiest step that changes something, or returns {} when none does.
static func _step(puzzle: Dictionary, options: Array, rects: Array, up_to: int) -> Dictionary:
    for i in range(options.size()):
        if rects[i].is_empty() and options[i].size() == 1:
            rects[i] = options[i][0][0]
            _strike(options, i, options[i][0][1], options[i][0][2])
            return {"rule": ONLY, "clue": i, "cells": [], "rect": rects[i]}
    if up_to >= REACH:
        var reach: Dictionary = _reach(puzzle, options, rects)
        if not reach.is_empty():
            return reach
    if up_to >= CORE:
        return _core(puzzle, options, rects)
    return {}


## Removes from every other clue the rectangles that touch these squares. True when any went.
static func _strike(options: Array, keep: int, low: int, high: int) -> bool:
    var changed: bool = false
    for i in range(options.size()):
        if i == keep:
            continue
        var left: Array = options[i].filter(func(option: Array) -> bool:
            return (option[1] & low) == 0 and (option[2] & high) == 0)
        if left.size() < options[i].size():
            options[i] = left
            changed = true
    return changed


static func _reach(puzzle: Dictionary, options: Array, rects: Array) -> Dictionary:
    var once := [0, 0]
    var twice := [0, 0]
    var spans: Array = []
    for list in options:
        var low: int = 0
        var high: int = 0
        for option in list:
            low |= option[1]
            high |= option[2]
        twice[0] |= once[0] & low
        twice[1] |= once[1] & high
        once[0] |= low
        once[1] |= high
        spans.append([low, high])
    for i in range(options.size()):
        if not rects[i].is_empty():
            continue
        var low: int = spans[i][0] & ~twice[0]
        var high: int = spans[i][1] & ~twice[1]
        for cell in cells_of(low, high):
            var bit_low: int = (1 << cell) if cell < HALF else 0
            var bit_high: int = (1 << (cell - HALF)) if cell >= HALF else 0
            var left: Array = options[i].filter(func(option: Array) -> bool:
                return (option[1] & bit_low) == bit_low and (option[2] & bit_high) == bit_high)
            if left.size() < options[i].size():
                options[i] = left
                return {"rule": REACH, "clue": i, "cells": [cell], "rect": []}
    return {}


static func _core(_puzzle: Dictionary, options: Array, rects: Array) -> Dictionary:
    for i in range(options.size()):
        if not rects[i].is_empty() or options[i].is_empty():
            continue
        var held: Array = core(options[i])
        if _strike(options, i, held[0], held[1]):
            return {"rule": CORE, "clue": i, "cells": cells_of(held[0], held[1]), "rect": []}
    return {}


static func cells_of(low: int, high: int) -> Array:
    var out: Array = []
    for bit in range(HALF):
        if low & (1 << bit):
            out.append(bit)
    for bit in range(HALF):
        if high & (1 << bit):
            out.append(bit + HALF)
    return out
