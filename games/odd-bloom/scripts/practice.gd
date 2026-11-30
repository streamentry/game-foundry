extends RefCounted
## Practice: endless rounds built at runtime from the same pattern rules as the journey
## (pattern_factory.gd). Round n is fixed by its seed, so the same n always gives the same
## board on every device. A round never equals the round before it. Practice never reads or
## writes journey progress, unlocks or milestones; its hints use the key "practice-<seed>".

const Factory = preload("res://scripts/pattern_factory.gd")
const BASE_SEED: int = 20261129
const SIZES: Array = [6, 9, 12, 16, 20, 25]
## Values the card renderer draws distinctly (same sets as tools/levelgen/odd-bloom.py).
const DRAWN := {
    "petals": [3, 4, 5, 6, 7, 8],
    "rings": [1, 2],
    "leaves": [0, 1, 2, 3],
    "style": [0, 1],
    "mark": [0, 1],
}

static var _cache: Dictionary = {}


## Seed of round `index`; `salt` moves past a seed whose board repeats the round before it.
static func seed_for(index: int, salt: int = 0) -> int:
    return BASE_SEED + index * 7919 + salt * 104729


## The round for `index` (0 or more). Cached, so stepping forward one round at a time is cheap.
static func round_for(index: int) -> Dictionary:
    var i: int = maxi(0, index)
    if _cache.has(i):
        return _cache[i]
    var previous_key: String = "" if i == 0 else str(round_for(i - 1)["key"])
    var salt: int = 0
    var board: Dictionary = _generate(seed_for(i, salt), i)
    while str(board["key"]) == previous_key:
        salt += 1
        board = _generate(seed_for(i, salt), i)
    _cache[i] = board
    return board


## Hint key for a practice round: one per seed, separate from journey and daily keys.
static func hint_key(board: Dictionary) -> String:
    return "practice-%d" % int(board["seed"])


static func _generate(seed_value: int, index: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var count: int = SIZES[rng.randi_range(0, SIZES.size() - 1)]
    var field: String = Factory.FIELDS[rng.randi_range(0, Factory.FIELDS.size() - 1)]
    var options: Array = DRAWN[field]
    var usual: int = options[rng.randi_range(0, options.size() - 1)]
    var different: int = usual
    while different == usual:
        different = options[rng.randi_range(0, options.size() - 1)]
    var default_motif: Dictionary = Factory._default_motif()
    var typical: Dictionary = {}
    for name in Factory.FIELDS:
        if rng.randf() < 0.5:
            typical[name] = default_motif[name]
        else:
            var values: Array = DRAWN[name]
            typical[name] = values[rng.randi_range(0, values.size() - 1)]
    typical[field] = usual
    var odd: Dictionary = typical.duplicate(true)
    odd[field] = different
    var answer: int = rng.randi_range(0, count - 1)
    var cards: Array = []
    for i in range(count):
        cards.append(odd.duplicate(true) if i == answer else typical.duplicate(true))
    return {
        "name": "Practice round %d" % (index + 1),  # z4: not ui
        "count": count,
        "columns": Factory.columns_for(count),
        "cards": cards,
        "answer": answer,
        "feature": field,
        "seed": seed_value,
        "key": "%d|%s|%s" % [count, _motif_text(typical), _motif_text(odd)],
    }


static func _motif_text(motif: Dictionary) -> String:
    var parts := PackedStringArray()
    for name in Factory.FIELDS:
        parts.append(str(motif[name]))
    return ",".join(parts)
