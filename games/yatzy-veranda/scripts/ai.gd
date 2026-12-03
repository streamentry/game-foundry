extends RefCounted
## Maren, the neighbour (DESIGN.md §Maren). Static and pure: the same dice, card and
## seed always give the same decision.
##
## Holding: each of the 31 hold subsets that rerolls something is valued by 80
## seeded completions of the remaining rolls (a cheap keep rule for later rolls);
## keeping everything (stop and score) competes with them directly. Scoring: the
## box with the best value. A value is points plus the extra-Yatzy bonus, a small
## weight for staying on track for the upper bonus, and a penalty for zeroing
## Yatzy or the large straight while many boxes are still open.
##
## Box values depend only on the face counts of the dice, so completions are
## tracked as a count key (base 6, one digit per face) and values are cached per
## card. Both hold decisions of one turn share that cache.

const R = preload("res://scripts/rules.gd")

const SAMPLES := 80
## Hold-mask value meaning "stop rolling and score now".
const KEEP_ALL := 31
const UPPER_WEIGHT := 0.5
const ZERO_PENALTY := {"yatzy": 30.0, "large_straight": 20.0}
const EARLY_OPEN := 4
## Base-6 weight of one die of each face: a dice multiset has a unique key.
const KEY_WEIGHT := [0, 1, 6, 36, 216, 1296, 7776]

static var _cache_sig := ""
static var _cache: Dictionary = {}


## Hold decision: returns the dice to keep as a bit mask (bit i = die i), or
## KEEP_ALL to stop and score. `rolls_left` is the number of rolls still allowed.
static func choose_hold(dice: Array, rolls_left: int, card: Dictionary, style: int, seed_value: int) -> int:
	if rolls_left < 1 or dice.size() != 5:
		return KEEP_ALL
	var cache := _cache_for(style, card)
	var base := PackedInt32Array()
	for v in dice:
		base.append(int(v))
	var d := PackedInt32Array()
	d.resize(5)
	var c := PackedInt32Array()
	c.resize(7)
	var best := _value(style, _key(dice), card, cache)
	var best_mask := KEEP_ALL
	var rng := RandomNumberGenerator.new()
	for mask in range(KEEP_ALL):
		rng.seed = seed_value
		var sum := 0.0
		for s in SAMPLES:
			sum += _value(style, _sample(base, mask, rolls_left, rng, d, c), card, cache)
		var v := sum / SAMPLES
		if v > best:
			best = v
			best_mask = mask
	return best_mask


## Scoring decision: the legal box with the best value ("" when none is open).
static func choose_box(dice: Array, card: Dictionary, style: int) -> String:
	return String(best_box(style, dice, card)["box"])


## Best legal box and its value, as {box, value}.
static func best_box(style: int, dice: Array, card: Dictionary) -> Dictionary:
	var pick := ""
	var best := -INF
	for b in R.legal_boxes(style, dice, card):
		var v := box_value(style, String(b), dice, card)
		if v > best:
			best = v
			pick = String(b)
	return {"box": pick, "value": best if pick != "" else 0.0}


static func box_value(style: int, box: String, dice: Array, card: Dictionary) -> float:
	var pts := R.score(style, box, dice, card)
	var v := float(R.gain(style, box, dice, card))
	var face := R.face_of(box)
	if face > 0 and R.upper_sum(card) < R.UPPER_TARGET:
		v += UPPER_WEIGHT * float(pts - 3 * face)
	if pts == 0 and ZERO_PENALTY.has(box) and _open(style, card) >= EARLY_OPEN:
		v -= float(ZERO_PENALTY[box])
	return v


## One simulated turn for Maren alone (used by the rules simulation test). Applies the
## same decisions the game makes: hold, reroll the rest, then score the best box.
static func simulate_turn(style: int, card: Dictionary, rng: RandomNumberGenerator, seed_value: int) -> Dictionary:
	var d: Array = R.roll(rng, 5)
	var rolls := 1
	while rolls < 3:
		var keep := choose_hold(d, 3 - rolls, card, style, seed_value + rolls)
		if keep == KEEP_ALL:
			break
		for i in range(5):
			if ((keep >> i) & 1) == 0:
				d[i] = rng.randi_range(1, 6)
		rolls += 1
	var box := choose_box(d, card, style)
	var gain := R.gain(style, box, d, card)
	return {"card": R.commit(style, box, d, card), "box": box, "gain": gain, "dice": d, "rolls": rolls}


## Values depend only on the card and style, so the two hold decisions of one turn share them.
static func _cache_for(style: int, card: Dictionary) -> Dictionary:
	var sig := "%d|%s" % [style, str(card)]
	if sig != _cache_sig:
		_cache_sig = sig
		_cache = {}
	return _cache


static func _open(style: int, card: Dictionary) -> int:
	return R.boxes(style).size() - R.filled_count(style, card)


static func _key(dice: Array) -> int:
	var key := 0
	for v in dice:
		key += KEY_WEIGHT[int(v)]
	return key


## Dice (in face order) for a count key; used only on a cache miss.
static func _dice_of_key(key: int) -> Array:
	var out: Array = []
	var k := key
	for f in range(1, 7):
		for n in range(k % 6):
			out.append(f)
		k /= 6
	return out


## One completion: rerolls the unheld dice of `base` for each remaining roll. Later
## rolls keep by the cheap rule. Returns the count key of the final five dice.
static func _sample(base: PackedInt32Array, mask: int, rolls_left: int, rng: RandomNumberGenerator,
		d: PackedInt32Array, c: PackedInt32Array) -> int:
	for i in range(5):
		d[i] = base[i]
	var hold := mask
	for step in range(rolls_left):
		for i in range(5):
			if ((hold >> i) & 1) == 0:
				d[i] = rng.randi_range(1, 6)
		if step < rolls_left - 1:
			hold = _cheap_keep(d, c)
	var key := 0
	for i in range(5):
		key += KEY_WEIGHT[d[i]]
	return key


## Keeps every die of the face with the most points among pairs or better; with no
## pair, keeps the ones and fives.
static func _cheap_keep(d: PackedInt32Array, c: PackedInt32Array) -> int:
	for f in range(7):
		c[f] = 0
	for i in range(5):
		c[d[i]] += 1
	var best_face := 0
	var best_points := 0
	for f in range(1, 7):
		var points := c[f] * f
		if c[f] >= 2 and points >= best_points:
			best_points = points
			best_face = f
	var mask := 0
	for i in range(5):
		var face := d[i]
		var keep := (face == best_face) if best_face > 0 else (face == 1 or face == 5)
		if keep:
			mask |= 1 << i
	return mask


## Value of a finished dice set by its count key: the best box, cached per card.
static func _value(style: int, key: int, card: Dictionary, cache: Dictionary) -> float:
	if cache.has(key):
		return float(cache[key])
	var val := float(best_box(style, _dice_of_key(key), card)["value"])
	cache[key] = val
	return val
