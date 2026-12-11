extends RefCounted
## Pure hint logic for Twin Frames. Static functions only; no randomness, no
## Node access. suggest() never mutates its input. Suggestions are advice:
## callers apply them with apply() (used by simulations and tests).

const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")

const EMPTY_WEIGHT: int = 10
const PAIR_WEIGHT: int = 25
const TOP_WEIGHT: int = 2
const OVER_PENALTY: int = 1000


## Returns {} when the game is over. Otherwise the best expose or changing swipe
## by a one-ply score. Swipes are judged on the slide alone: the next spawn is
## random, so the hint never peeks at it (one tile is assumed to arrive).
static func suggest(state: Dictionary) -> Dictionary:
    if bool(state["over"]):
        return {}
    var best: Dictionary = {}
    var best_score: int = 0
    for cell in Rules.matches(state):
        var c: int = int(cell)
        var s: int = _score(state, Rules.expose(state, c), 0)
        if best.is_empty() or s > best_score:
            best = {"kind": "expose", "cell": c, "text": _expose_text(c, int(state["a"][c]))}
            best_score = s
    for direction in Rules.DIRECTIONS:
        var next_a: Array = Rules.slide_frame(state["a"], direction)
        var next_b: Array = Rules.slide_frame(state["b"], direction)
        if next_a == state["a"] and next_b == state["b"]:
            continue
        var slid: Dictionary = state.duplicate()
        slid["a"] = next_a
        slid["b"] = next_b
        var s: int = _score(state, slid, 1)
        if best.is_empty() or s > best_score:
            best = {"kind": "swipe", "direction": direction,
                "text": _swipe_text(direction, _aligned_pairs(next_a, next_b))}
            best_score = s
    return best


## Higher is better: points gained, room left (after `arriving` new tiles),
## ready pairs, the brightest tile, and a heavy penalty for ending the game.
static func _score(before: Dictionary, after: Dictionary, arriving: int) -> int:
    var empty: int = _empty_count(after["a"]) + _empty_count(after["b"]) - arriving
    var top: int = 0
    for v in after["a"] + after["b"]:
        top = maxi(top, int(v))
    var s: int = int(after["score"]) - int(before["score"])
    s += EMPTY_WEIGHT * empty + PAIR_WEIGHT * Rules.matches(after).size() + TOP_WEIGHT * top
    if arriving == 0 and Rules.is_game_over(after):
        s -= OVER_PENALTY
    return s


## Applies a suggestion from suggest(). Unknown or empty suggestions return a copy.
static func apply(state: Dictionary, suggestion: Dictionary) -> Dictionary:
    var kind: String = String(suggestion.get("kind", ""))
    if kind == "expose":
        return Rules.expose(state, int(suggestion["cell"]))
    if kind == "swipe":
        return Rules.apply_move(state, String(suggestion["direction"]))
    return state.duplicate(true)


static func _aligned_pairs(next_a: Array, next_b: Array) -> int:
    var found: int = 0
    for i in range(Rules.CELLS):
        var tier: int = int(next_a[i])
        if tier > 0 and tier < Rules.MAX_TIER and tier == int(next_b[i]):
            found += 1
    return found


static func _empty_count(cells: Array) -> int:
    var found: int = 0
    for value in cells:
        if int(value) == 0:
            found += 1
    return found


static func _expose_text(cell: int, tier: int) -> String:
    var row: int = floori(float(cell) / float(Rules.SIZE)) + 1
    var column: int = cell % Rules.SIZE + 1
    var tier_name: String = Palette.TIER_NAMES[tier]
    return "Tap row %d, column %d: both frames hold %s there." % [row, column, tier_name]


static func _swipe_text(direction: String, pairs: int) -> String:
    var label: String = direction.capitalize()
    if pairs > 0:
        var pair_word: String = "1 pair" if pairs == 1 else "%d pairs" % pairs
        return "Swipe %s: it lines up %s." % [label, pair_word]
    return "Swipe %s: it keeps the most room open." % label
