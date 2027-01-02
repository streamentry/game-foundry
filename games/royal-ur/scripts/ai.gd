extends RefCounted
## The computer players. Each is handed a view of the board (pieces, turn, the current throw,
## the options) and nothing else: no later throw can be known to it. API: see rules.gd.
##
## easy   takes any piece it can bear off; otherwise sometimes any move, mostly the greedy one.
## steady looks one move ahead: progress, danger, rosettes.
## sharp  expectimax over its move, then all five results of the next throw and the best answer
##        to each (two plies), judging the boards with weights fitted by self-play.

const Rules = preload("res://scripts/rules.gd")

const EASY := 0
const STEADY := 1
const SHARP := 2

## Throws looked at by sharp, counting the one in hand.
const PLIES := 2
## Of 100 easy moves, about this many are picked without looking.
const EASY_CARELESS := 40

## Sharp's judgement: the logistic of a weighted sum, as the chance that the side about to throw
## wins. The first set weighs that side's pieces, the second the other side's.
## Order: waiting / 7, borne off / 7, a piece on 1 .. 14, progress at risk / 10, pieces at risk,
## progress / 105.
const OWN := [-1.311, 1.373,
	-0.119, -0.120, -0.121, -0.170, -0.122, -0.090, -0.069, 0.056, -0.003, 0.035, 0.084, 0.136, 0.196, 0.112,
	-0.189, 0.067, 1.415]
const OTHER := [1.352, -1.344,
	0.125, 0.121, 0.113, 0.158, 0.110, 0.099, 0.079, -0.124, 0.001, -0.019, -0.067, -0.120, -0.189, -0.100,
	0.471, -0.141, -1.384]
const BIAS := 0.035

## Sums over half a board, worked out once: [role][occupied or threatened][low or high] by the
## seven bits of the half.
static var _sums: PackedFloat64Array = PackedFloat64Array()


## The `from` of the move `level` makes, or -1 when there is nothing to move.
static func choose(view: Dictionary, level: int) -> int:
	var value := int(view.get("throw", -1))
	if value <= 0:
		return -1
	var side := int(view["turn"])
	var count := int(view["options"]["pieces"])
	var safe := bool(view["options"]["safe_middle"])
	var me := Rules.scan(view["pieces"][side])
	var them := Rules.scan(view["pieces"][1 - side])
	var open := Rules.destinations(me.x, me.y, them.x, value, safe)
	var froms: Array = []
	for to in range(value, Rules.OFF + 1):
		if open & (1 << to):
			froms.append(to - value)
	if froms.size() < 2:
		return froms[0] if froms.size() == 1 else -1
	var my_off := count - me.y - _pieces(me.x)
	var their_off := count - them.y - _pieces(them.x)
	if level <= EASY:
		return _easy(view, froms, value, them.x)
	var best := -1
	var best_score := -INF
	if level == STEADY:
		for from: int in froms:
			var score := _steady(me.x, me.y, my_off, them.x, them.y, their_off, from, from + value, safe, count)
			if score > best_score:
				best_score = score
				best = from
		return best
	_build()
	for from: int in froms:
		var score := _after(me.x, me.y, my_off, them.x, them.y, their_off, from, from + value, PLIES - 1, safe, count)
		if score > best_score:
			best_score = score
			best = from
	return best


# --- easy ----------------------------------------------------------------------------------

static func _easy(view: Dictionary, froms: Array, value: int, theirs: int) -> int:
	for from: int in froms:
		if from + value == Rules.OFF:
			return from
	# The same board and throw always give the same choice: a mix of what is in view.
	var x := _mix(2166136261, value)
	x = _mix(x, int(view["turn"]))
	for side in 2:
		for p: Variant in view["pieces"][side]:
			x = _mix(x, int(p))
	x = ((x ^ (x >> 13)) * 0x5bd1e995) & 0xFFFFFFFF
	x = x ^ (x >> 15)
	if x % 100 < EASY_CARELESS:
		return froms[(x >> 8) % froms.size()]
	var best := -1
	var best_score := -1
	for from: int in froms:
		var to := from + value
		var score := to
		if Rules.is_shared(to) and theirs & (1 << to):
			score += 50
		if Rules.is_rosette(to):
			score += 30
		if score > best_score:
			best_score = score
			best = from
	return best


static func _mix(x: int, v: int) -> int:
	return ((x ^ (v + 1)) * 16777619) & 0xFFFFFFFF


# --- steady --------------------------------------------------------------------------------

static func _steady(am: int, aw: int, ao: int, bm: int, bw: int, bo: int, from: int, to: int, safe: bool, count: int) -> float:
	if from == Rules.WAITING:
		aw -= 1
	else:
		am &= ~(1 << from)
	if to == Rules.OFF:
		ao += 1
		if ao == count:
			return INF
	else:
		am |= 1 << to
	if Rules.is_shared(to) and bm & (1 << to):
		bm &= ~(1 << to)
		bw += 1
	var score := _standing(am, ao, bm, safe) - _standing(bm, bo, am, safe)
	if Rules.is_rosette(to):
		score += 5.0
	return score


static func _standing(mine: int, off: int, theirs: int, safe: bool) -> float:
	var score := off * 20.0
	for pos in range(1, Rules.OFF):
		if not mine & (1 << pos):
			continue
		score += pos
		if pos == Rules.MIDDLE:
			score += 4.0
		if Rules.is_shared(pos) and not (safe and pos == Rules.MIDDLE):
			var hit := 0
			for t in range(1, 5):
				if pos - t >= 1 and theirs & (1 << (pos - t)):
					hit += Rules.WEIGHTS[t]
			score -= hit / 16.0 * (pos + 2)
	return score


# --- sharp ---------------------------------------------------------------------------------

## The chance that side A, having just moved from `from` to `to`, goes on to win, looking
## `depth` more throws ahead.
static func _after(am: int, aw: int, ao: int, bm: int, bw: int, bo: int, from: int, to: int, depth: int, safe: bool, count: int) -> float:
	if from == Rules.WAITING:
		aw -= 1
	else:
		am &= ~(1 << from)
	if to == Rules.OFF:
		ao += 1
		if ao == count:
			return 1.0
	else:
		am |= 1 << to
		if to >= 5 and to <= 12 and bm & (1 << to):
			bm &= ~(1 << to)
			bw += 1
		if to == 4 or to == Rules.MIDDLE or to == 14:
			return _value(am, aw, ao, bm, bw, bo, depth, safe, count)
	return 1.0 - _value(bm, bw, bo, am, aw, ao, depth, safe, count)


## The chance that side A, about to throw, wins.
static func _value(am: int, aw: int, ao: int, bm: int, bw: int, bo: int, depth: int, safe: bool, count: int) -> float:
	if depth <= 0:
		return _judge(am, aw, ao, bm, bw, bo, safe)
	var total := 0.0
	for value in 5:
		var open := Rules.destinations(am, aw, bm, value, safe)
		if open == 0:
			total += Rules.WEIGHTS[value] * (1.0 - _value(bm, bw, bo, am, aw, ao, depth - 1, safe, count))
			continue
		var best := 0.0
		for to in range(value, Rules.OFF + 1):
			if open & (1 << to):
				best = maxf(best, _after(am, aw, ao, bm, bw, bo, to - value, to, depth - 1, safe, count))
		total += Rules.WEIGHTS[value] * best
	return total / 16.0


static func _judge(am: int, aw: int, ao: int, bm: int, bw: int, bo: int, safe: bool) -> float:
	var hittable := Rules.SHARED_BITS & ~(1 << Rules.MIDDLE) if safe else Rules.SHARED_BITS
	var z := BIAS
	z += (OWN[0] * aw + OWN[1] * ao) / 7.0 + OWN[18] * ao * 15.0 / 105.0
	z += (OTHER[0] * bw + OTHER[1] * bo) / 7.0 + OTHER[18] * bo * 15.0 / 105.0
	z += _sums[(am >> 1) & 127] + _sums[128 + (am >> 8)]
	z += _sums[512 + ((bm >> 1) & 127)] + _sums[640 + (bm >> 8)]
	# What the next throws could hit, one throw value at a time.
	for t in range(1, 5):
		var hits := (bm << t) & am & hittable
		if hits:
			z += Rules.WEIGHTS[t] * (_sums[256 + ((hits >> 1) & 127)] + _sums[384 + (hits >> 8)])
		hits = (am << t) & bm & hittable
		if hits:
			z += Rules.WEIGHTS[t] * (_sums[768 + ((hits >> 1) & 127)] + _sums[896 + (hits >> 8)])
	return 1.0 / (1.0 + exp(-z))


static func _build() -> void:
	if _sums.size() == 1024:
		return
	var sums := PackedFloat64Array()
	sums.resize(1024)
	for role in 2:
		var w: Array = OWN if role == 0 else OTHER
		for half in 2:
			for bits in 128:
				var occupied := 0.0
				var threatened := 0.0
				for i in 7:
					if bits & (1 << i):
						var pos := 1 + half * 7 + i
						occupied += w[1 + pos] + w[18] * pos / 105.0
						threatened += w[16] * pos / 160.0 + w[17] / 16.0
				sums[role * 512 + half * 128 + bits] = occupied
				sums[role * 512 + 256 + half * 128 + bits] = threatened
	_sums = sums


static func _pieces(mask: int) -> int:
	var n := 0
	while mask:
		mask &= mask - 1
		n += 1
	return n
