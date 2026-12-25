extends RefCounted
## Endless big gardens, made on the device from (size, level, number). The same three values
## always give the same garden, on every phone, so nothing has to be downloaded or stored.
## A garden is only used when Solver finishes it by deduction and needs exactly its level's rule.

const Solver = preload("res://scripts/big_solver.gd")
## [rows, columns]. At most nine columns: a tenth would push the squares under 44 px.
const SIZES: Array = [[8, 8], [10, 8], [12, 9]]
const LEVELS: int = 3
## Change this only with a new save version: it changes every garden.
const RECIPE: int = 1
const MAX_AREA: Array = [10, 12, 14]
const MOVES: int = 90


static func make(size: int, level: int, number: int) -> Dictionary:
    var maker := begin(size, level, number)
    while maker["puzzle"].is_empty():
        advance(maker)
    return maker["puzzle"]


## Starts making a garden. Call advance() until maker["puzzle"] is filled: each call is short,
## so a phone can keep drawing while it works. How the calls are spread never changes the garden.
static func begin(size: int, level: int, number: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = ((RECIPE * 10 + size) * 10 + level) * 1000003 + number
    return {"size": size, "level": level, "number": number, "rng": rng,
        "puzzle": {}, "draft": {}, "left": 0, "score": 0}


static func advance(maker: Dictionary) -> void:
    if maker["left"] <= 0:
        _new_draft(maker)
    else:
        _move_a_number(maker)
        maker["left"] -= 1


static func _new_draft(maker: Dictionary) -> void:
    var rng: RandomNumberGenerator = maker["rng"]
    var shape: Array = SIZES[maker["size"]]
    var solution: Array = tiling(shape[0], shape[1], MAX_AREA[maker["size"]], rng)
    if solution.is_empty():
        return
    var clues: Array = []
    for rect in solution:
        clues.append(_number_in(rect, rng))
    maker["draft"] = {"rows": shape[0], "cols": shape[1], "clues": clues, "solution": solution}
    maker["left"] = MOVES
    maker["score"] = _judge(maker, maker["draft"])


static func _number_in(rect: Array, rng: RandomNumberGenerator) -> Array:
    return [rect[0] + rng.randi_range(0, rect[2] - 1), rect[1] + rng.randi_range(0, rect[3] - 1), rect[2] * rect[3]]


## Moves one number inside its own rectangle and keeps the change when more can be worked out.
static func _move_a_number(maker: Dictionary) -> void:
    var rng: RandomNumberGenerator = maker["rng"]
    var draft: Dictionary = maker["draft"]
    var open: Array = maker["open"]
    var which: int = open[rng.randi_range(0, open.size() - 1)] if not open.is_empty() \
        else rng.randi_range(0, draft["clues"].size() - 1)
    var trial: Dictionary = draft.duplicate(true)
    trial["clues"][which] = _number_in(trial["solution"][which], rng)
    var kept: Array = open
    var score: int = _judge(maker, trial)
    if score >= int(maker["score"]):
        maker["draft"] = trial
        maker["score"] = score
    else:
        maker["open"] = kept


## Rectangles worked out with the level's rules. A finished board at the right level is done.
static func _judge(maker: Dictionary, draft: Dictionary) -> int:
    var solved: Dictionary = Solver.solve(draft, [], int(maker["level"]) + 1)
    var open: Array = []
    for i in range(solved["rects"].size()):
        if solved["rects"][i].is_empty():
            open.append(i)
    maker["open"] = open
    if solved["solved"] and int(solved["hardest"]) == int(maker["level"]) + 1:
        maker["puzzle"] = draft
    return draft["clues"].size() - open.size()


## Splits a board into rectangles of 2 to `largest` squares, or [] when a lone square is left.
static func tiling(rows: int, cols: int, largest: int, rng: RandomNumberGenerator) -> Array:
    var used: Array = []
    used.resize(rows * cols)
    used.fill(false)
    var out: Array = []
    for cell in range(rows * cols):
        if used[cell]:
            continue
        var row: int = cell / cols
        var col: int = cell % cols
        var run: int = 0
        while col + run < cols and not used[cell + run]:
            run += 1
        var fits: Array = []
        for height in range(1, rows - row + 1):
            for width in range(1, run + 1):
                if height * width < 2 or height * width > largest:
                    continue
                # Thick beds are likelier than long strips, which read as stripes.
                for weight in range(mini(height, width)):
                    fits.append([row, col, height, width])
        if fits.is_empty():
            return []
        var rect: Array = fits[rng.randi_range(0, fits.size() - 1)]
        for r in range(row, row + int(rect[2])):
            for c in range(col, col + int(rect[3])):
                used[r * cols + c] = true
        out.append(rect)
    return out
