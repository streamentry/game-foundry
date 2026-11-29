extends RefCounted
## Sixty sessions generated from their index (0..59). Nothing is stored: session(i)
## always returns the same parameters. A session is a number of arrival waves; each
## wave brings `burst` thoughts at the same moment. Ramp: more labels, bigger bursts,
## a smaller ring, faster drift and a larger share of neutral thoughts as the index
## rises. Slow pace is always the gentler setting of the same session (note_rules.gd).

const Catalog = preload("res://scripts/note_catalog.gd")

const COUNT: int = 60
const BASE_SEED: int = 1000
const SEED_STRIDE: int = 7919


## Thoughts that arrive together in each wave.
static func burst_size(index: int) -> int:
    if index < 8:
        return 1
    if index < 24:
        return 2
    return 3


static func label_count(index: int) -> int:
    if index < 8:
        return 2
    if index < 18:
        return 3
    if index < 32:
        return 4
    return 5


## Every Nth arrival is a neutral thought (the one that can only be named).
static func neutral_every(index: int) -> int:
    if index < 16:
        return 4
    if index < 34:
        return 3
    return 2


static func session(i: int) -> Dictionary:
    var index: int = clampi(i, 0, COUNT - 1)
    var t: float = float(index) / float(COUNT - 1)
    var labels: Array = Catalog.ORDER.slice(0, label_count(index))
    var weights: Dictionary = {}
    for label in labels:
        weights[label] = Catalog.WEIGHTS[label]
    var burst: int = burst_size(index)
    var waves: int = 8 + int(roundf(4.0 * t))
    return {
        "index": index,
        "seed": BASE_SEED + SEED_STRIDE * index,
        "waves": waves,
        "burst": burst,
        "total": waves * burst,
        "labels": labels,
        "weights": weights,
        "speed": 9.0 + 3.0 * t,
        # Gap between waves in Slow. Long enough that a burst clears before the next one.
        "gap": maxf(4.6 - 1.4 * t, float(burst) * 1.7),
        "ring": 110.0 - 38.0 * t,
        "neutral_every": neutral_every(index),
    }


## A session is open when it is the first one or the one after a cleared session.
static func is_unlocked(index: int, cleared: int) -> bool:
    return index >= 0 and index < COUNT and index <= mini(cleared, COUNT - 1)
