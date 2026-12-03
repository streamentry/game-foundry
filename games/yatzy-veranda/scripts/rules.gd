extends RefCounted
## Yatzy Veranda rules (DESIGN.md §Rules). Pure static functions: no nodes, and
## randomness only through a RandomNumberGenerator passed in.
##
## A card is a Dictionary of filled boxes: {box_id: points}. The extra-Yatzy count
## lives under EXTRA (absent means none). Cards are never mutated: commit() returns
## a new card. Dice are an Array of five ints 1..6.

const CLASSIC := 0
const NORDIC := 1
const EXTRA := "extra_yatzy"
const EXTRA_BONUS := 100
const UPPER_TARGET := 63
const UPPER_BONUS := [35, 50]
const FULL_HOUSE := 25
const SMALL_STRAIGHT := 30
const LARGE_STRAIGHT := 40
const NORDIC_SMALL := 15
const NORDIC_LARGE := 20
const YATZY := 50

const FACES := ["ones", "twos", "threes", "fours", "fives", "sixes"]
const CLASSIC_LOWER := ["three_kind", "four_kind", "full_house", "small_straight", "large_straight", "yatzy", "chance"]
const NORDIC_LOWER := ["one_pair", "two_pairs", "three_kind", "four_kind", "small_straight", "large_straight", "full_house", "chance", "yatzy"]
const NAMES := {
	"ones": "Ones", "twos": "Twos", "threes": "Threes", "fours": "Fours", "fives": "Fives", "sixes": "Sixes",
	"three_kind": "Three of a kind", "four_kind": "Four of a kind", "full_house": "Full house",
	"small_straight": "Small straight", "large_straight": "Large straight", "yatzy": "Yatzy",
	"chance": "Chance", "one_pair": "One pair", "two_pairs": "Two pairs",
}
const SINGULAR := ["", "one", "two", "three", "four", "five", "six"]
const COUNT_WORDS := ["", "one", "two", "three", "four", "five"]


## Box ids in card order for a style: six upper faces, then the lower section.
## Built once per style: callers must not modify the returned array.
static var _box_lists: Dictionary = {}


static func boxes(style: int) -> Array:
	if not _box_lists.has(style):
		var out: Array = FACES.duplicate()
		out.append_array(CLASSIC_LOWER if style == CLASSIC else NORDIC_LOWER)
		_box_lists[style] = out
	return _box_lists[style]


static func box_name(box: String) -> String:
	return String(NAMES.get(box, box))


## 1..6 for an upper box, 0 for a lower box.
static func face_of(box: String) -> int:
	var i := FACES.find(box)
	return i + 1 if i >= 0 else 0


static func counts(dice: Array) -> Array:
	var c: Array = [0, 0, 0, 0, 0, 0, 0]
	for d in dice:
		c[int(d)] += 1
	return c


static func top(c: Array) -> int:
	var m := 0
	for f in range(1, 7):
		m = maxi(m, int(c[f]))
	return m


## True when faces from..from+length-1 each appear at least once.
static func has_run(c: Array, from: int, length: int) -> bool:
	for f in range(from, from + length):
		if int(c[f]) < 1:
			return false
	return true


## True when exactly the faces from..from+length-1 appear, once each.
static func exact_run(c: Array, from: int, length: int) -> bool:
	for f in range(1, 7):
		var want := 1 if f >= from and f < from + length else 0
		if int(c[f]) != want:
			return false
	return true


## A face with at least `three` dice and a different face with at least `two`.
static func has_pattern(c: Array, three: int, two: int) -> bool:
	for f in range(1, 7):
		if int(c[f]) < three:
			continue
		for g in range(1, 7):
			if g != f and int(c[g]) >= two:
				return true
	return false


static func highest(c: Array, n: int) -> int:
	for f in range(6, 0, -1):
		if int(c[f]) >= n:
			return f
	return 0


static func faces_at_least(c: Array, n: int) -> Array:
	var out: Array = []
	for f in range(6, 0, -1):
		if int(c[f]) >= n:
			out.append(f)
	return out


static func top_face(dice: Array) -> int:
	return counts(dice).find(5)


static func sum_of(dice: Array) -> int:
	var s := 0
	for d in dice:
		s += int(d)
	return s


## Five alike with the Yatzy box already holding 50 (Classic only).
static func extra_yatzy(style: int, dice: Array, card: Dictionary) -> bool:
	if style != CLASSIC or dice.size() != 5:
		return false
	return top(counts(dice)) == 5 and int(card.get("yatzy", -1)) == YATZY


## Points for a box, before any extra-Yatzy bonus. Joker-aware (Classic).
static func score(style: int, box: String, dice: Array, card: Dictionary) -> int:
	if dice.size() != 5 or not boxes(style).has(box):
		return 0
	var c := counts(dice)
	var face := face_of(box)
	if face > 0:
		return int(c[face]) * face
	return _lower_score(style, box, dice, c, extra_yatzy(style, dice, card))


static func _lower_score(style: int, box: String, dice: Array, c: Array, joker: bool) -> int:
	var sum := sum_of(dice)
	match box:
		"three_kind":
			if style == NORDIC:
				var t := highest(c, 3)
				return 3 * t if t > 0 else 0
			return sum if top(c) >= 3 else 0
		"four_kind":
			if style == NORDIC:
				var q := highest(c, 4)
				return 4 * q if q > 0 else 0
			return sum if top(c) >= 4 else 0
		"chance":
			return sum
		"yatzy":
			return YATZY if top(c) == 5 else 0
		"full_house":
			if style == CLASSIC:
				return FULL_HOUSE if (top(c) == 5 or has_pattern(c, 3, 2)) else 0
			return sum if has_pattern(c, 3, 2) else 0
		"small_straight":
			if style == CLASSIC:
				var run := joker or has_run(c, 1, 4) or has_run(c, 2, 4) or has_run(c, 3, 4)
				return SMALL_STRAIGHT if run else 0
			return NORDIC_SMALL if exact_run(c, 1, 5) else 0
		"large_straight":
			if style == CLASSIC:
				return LARGE_STRAIGHT if (joker or has_run(c, 1, 5) or has_run(c, 2, 5)) else 0
			return NORDIC_LARGE if exact_run(c, 2, 5) else 0
		"one_pair":
			var p := highest(c, 2)
			return 2 * p if p > 0 else 0
		"two_pairs":
			var pairs := faces_at_least(c, 2)
			return 2 * (int(pairs[0]) + int(pairs[1])) if pairs.size() >= 2 else 0
	return 0


static func _any_empty_lower(style: int, card: Dictionary) -> bool:
	var lower: Array = CLASSIC_LOWER if style == CLASSIC else NORDIC_LOWER
	for b in lower:
		if not card.has(b):
			return true
	return false


## Whether `box` may take these dice now. Extra Yatzy forces the matching upper
## box while it is empty; afterwards it is a joker for any lower box.
static func legal(style: int, box: String, dice: Array, card: Dictionary) -> bool:
	if dice.size() != 5 or not boxes(style).has(box) or card.has(box):
		return false
	if not extra_yatzy(style, dice, card):
		return true
	var must: String = FACES[top_face(dice) - 1]
	if not card.has(must):
		return box == must
	if face_of(box) == 0:
		return true
	return not _any_empty_lower(style, card)


static func legal_boxes(style: int, dice: Array, card: Dictionary) -> Array:
	var out: Array = []
	for b in boxes(style):
		if legal(style, b, dice, card):
			out.append(b)
	return out


## Points this scoring adds to the total now, including the extra-Yatzy bonus.
static func gain(style: int, box: String, dice: Array, card: Dictionary) -> int:
	var bonus := EXTRA_BONUS if extra_yatzy(style, dice, card) else 0
	return score(style, box, dice, card) + bonus


## New card after scoring `box`. The caller checks legal() first.
static func commit(style: int, box: String, dice: Array, card: Dictionary) -> Dictionary:
	var out: Dictionary = card.duplicate()
	var extra := int(card.get(EXTRA, 0))
	if extra_yatzy(style, dice, card):
		extra += 1
	out[box] = score(style, box, dice, card)
	if extra > 0:
		out[EXTRA] = extra
	return out


static func upper_sum(card: Dictionary) -> int:
	var s := 0
	for f in FACES:
		s += int(card.get(f, 0))
	return s


## The upper bonus is earned as soon as the upper total reaches 63.
static func upper_bonus(style: int, card: Dictionary) -> int:
	return UPPER_BONUS[style] if upper_sum(card) >= UPPER_TARGET else 0


static func total(style: int, card: Dictionary) -> int:
	var t := upper_bonus(style, card) + EXTRA_BONUS * int(card.get(EXTRA, 0))
	for b in boxes(style):
		t += int(card.get(b, 0))
	return t


static func filled_count(style: int, card: Dictionary) -> int:
	var n := 0
	for b in boxes(style):
		if card.has(b):
			n += 1
	return n


static func game_over(style: int, card: Dictionary) -> bool:
	return filled_count(style, card) == boxes(style).size()


## Every key is a box of this style (or the extra count) and every value is a small int.
static func valid_card(style: int, card: Dictionary) -> bool:
	for k in card:
		var v: Variant = card[k]
		if not v is int:
			return false
		if k == EXTRA:
			if v < 0 or v > 13:
				return false
		elif not boxes(style).has(k) or v < 0 or v > YATZY:
			return false
	return true


static func valid_dice(d: Array) -> bool:
	if d.is_empty():
		return true
	if d.size() != 5:
		return false
	for v in d:
		if not v is int or v < 1 or v > 6:
			return false
	return true


static func roll(rng: RandomNumberGenerator, n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(rng.randi_range(1, 6))
	return out


## Plain words for the dice held by `mask`, e.g. "two fives and a six".
static func describe_kept(dice: Array, mask: int) -> String:
	var c: Array = [0, 0, 0, 0, 0, 0, 0]
	for i in range(dice.size()):
		if (mask >> i) & 1:
			c[int(dice[i])] += 1
	var parts: Array[String] = []
	for f in range(1, 7):
		var n := int(c[f])
		if n == 0:
			continue
		if n == 1:
			parts.append("a %s" % SINGULAR[f])
		else:
			parts.append("%s %s" % [COUNT_WORDS[n], FACES[f - 1]])
	return "nothing" if parts.is_empty() else " and ".join(parts)
