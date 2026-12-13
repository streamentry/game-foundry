extends RefCounted
## The computer. Three levels, all playing legal full turns from rules.gd.
##   easy   - plays a random legal step for each die.
##   medium - looks at every full way to play the roll and keeps the best by a
##            hand-made position score (hits, made points, lone checkers, progress).
##   hard   - takes the best few of those and looks one reply further: for each of the
##            21 rolls the player can throw, the player's best reply by the same score.
##            It stops at a time budget so a phone answers well under a second.
## It plays from the visible position only and never reads the dice before they are thrown.

const R = preload("res://scripts/rules.gd")

const LEVELS := ["Easy", "Medium", "Hard"]
const TOP_FOR_REPLY := 4
## Milliseconds the hard level may spend looking ahead. The scene lowers it in headless tests.
static var budget_ms := 450


# ── position score ──────────────────────────────────────────────────────────
## Chance the other side hits a lone checker on my point p (about, from the dice odds).
static func _hit_chance(opp: Array, p: int) -> float:
	var q: int = 25 - p
	var direct := {}
	var indirect := false
	for o in range(q + 1, 26):
		if int(opp[o]) > 0:
			var d: int = o - q
			if d <= 6:
				direct[d] = true
			elif d <= 12:
				indirect = true
	var n := direct.size()
	var pd := 0.0
	if n == 1:
		pd = 0.31
	elif n == 2:
		pd = 0.56
	elif n == 3:
		pd = 0.75
	elif n >= 4:
		pd = 0.86
	var pi := 0.12 if indirect else 0.0
	return 1.0 - (1.0 - pd) * (1.0 - pi)


static func _contact(me: Array, opp: Array) -> bool:
	var top := 0
	for p in range(25, 0, -1):
		if int(me[p]) > 0:
			top = p
			break
	if top == 0:
		return false
	for o in range(25, 0, -1):
		if int(opp[o]) > 0:
			return top > 25 - o
	return false


## How good the position is for the side whose row is `me`. Higher is better.
static func evaluate(me: Array, opp: Array) -> float:
	var s := float(R.pips(opp) - R.pips(me))
	s += 0.8 * (int(me[0]) - int(opp[0]))
	if not _contact(me, opp):
		return s
	var run := 0
	var best_run := 0
	for p in range(1, 25):
		var c: int = me[p]
		if c == 1:
			s -= _hit_chance(opp, p) * (float(25 - p) + 10.0)
		elif c >= 2:
			s += 1.0
			if p <= 6:
				s += 3.0
			elif p <= 12:
				s += 2.0
			elif p >= 19:
				s += 2.0
			if c > 4:
				s -= 1.5 * (c - 4)
		if c >= 2:
			run += 1
			best_run = maxi(best_run, run)
		else:
			run = 0
	if best_run >= 3:
		s += 3.0 * (best_run - 2)
	s -= 12.0 * int(me[25])
	s += 14.0 * int(opp[25])
	return s


static func _score_play(play: Dictionary, side: int) -> float:
	var b: Array = play["st"]["b"]
	return evaluate(b[side], b[1 - side])


# ── choosing a turn ─────────────────────────────────────────────────────────
## The steps to play for the side to move, in order.
static func choose(st: Dictionary, level: int) -> Array:
	if level <= 0:
		return _random_turn(st)
	var plays := R.plays(st)
	if plays.is_empty():
		return []
	var side: int = st["turn"]
	var scored: Array = []
	for p in plays:
		scored.append({"play": p, "score": _score_play(p, side)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	if level == 1 or scored.size() == 1:
		return scored[0]["play"]["steps"]
	return _look_ahead(st, scored)["play"]["steps"]


static func _random_turn(st: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(st["seed"]), int(st["rolls"]), 77])
	var out: Array = []
	var cur := st
	while true:
		var steps: Array = R.legal(cur)
		if steps.is_empty():
			break
		var pick: Dictionary = steps[rng.randi_range(0, steps.size() - 1)]
		out.append(pick)
		cur = R.apply_step(cur, pick)
	return out


## Re-ranks the best candidates by the average of the other side's best reply over all 21 rolls.
static func _look_ahead(st: Dictionary, scored: Array) -> Dictionary:
	var side: int = st["turn"]
	var cands: Array = scored.slice(0, mini(TOP_FOR_REPLY, scored.size()))
	var rolls: Array = []
	for a in range(1, 7):
		for b in range(a, 7):
			rolls.append([a, b, 1.0 if a == b else 2.0])
	rolls.sort_custom(func(x: Array, y: Array) -> bool: return x[2] > y[2])
	var deadline := Time.get_ticks_msec() + budget_ms
	var totals: Array = []
	for c in cands:
		totals.append(0.0)
	var weight := 0.0
	for r in rolls:
		if Time.get_ticks_msec() > deadline and weight > 0.0:
			break
		var round_scores: Array = []
		for c in cands:
			round_scores.append(_reply_value(c["play"]["st"], side, int(r[0]), int(r[1])))
		for i in cands.size():
			totals[i] += round_scores[i] * float(r[2])
		weight += float(r[2])
	var best := 0
	var best_val := -INF
	for i in cands.size():
		var v: float = totals[i] / weight + 0.15 * float(cands[i]["score"])
		if v > best_val:
			best_val = v
			best = i
	return cands[best]


## My score after the other side throws a and b and plays its best reply.
static func _reply_value(after_me: Dictionary, side: int, a: int, b: int) -> float:
	if after_me["phase"] == "over":
		return 1000.0
	var their := R.with_roll(R.end_turn(after_me), a, b)
	var replies := R.plays(their)
	if replies.is_empty():
		var bb: Array = after_me["b"]
		return evaluate(bb[side], bb[1 - side])
	var best_play: Dictionary = replies[0]
	var best := -INF
	for p in replies:
		var pb: Array = p["st"]["b"]
		var v := evaluate(pb[1 - side], pb[side])
		if v > best:
			best = v
			best_play = p
	var fb: Array = best_play["st"]["b"]
	if best_play["st"]["phase"] == "over":
		return -1000.0
	return evaluate(fb[side], fb[1 - side])


# ── hint ────────────────────────────────────────────────────────────────────
## The first step of the best medium-level play, with a one-sentence reason.
static func hint(st: Dictionary) -> Dictionary:
	var steps := choose(st, 1)
	if steps.is_empty():
		return {}
	var s: Dictionary = steps[0]
	return {"from": s["from"], "to": s["to"], "die": s["die"], "why": explain(st, s)}


static func explain(st: Dictionary, s: Dictionary) -> String:
	var side: int = st["turn"]
	var me: Array = st["b"][side]
	var opp: Array = st["b"][1 - side]
	var to: int = s["to"]
	if s["hit"]:
		return "It hits the computer's lone checker and sends it to the bar."
	if to == 0:
		return "It bears a checker off, which is progress that cannot be undone."
	if s["from"] == R.BAR:
		return "It brings your checker back in from the bar."
	if int(me[to]) == 1:
		return "It makes a point: two checkers together cannot be hit."
	if int(me[to]) >= 2:
		return "It adds to a point you already hold, which stays safe."
	if int(me[s["from"]]) == 1 and to >= 1:
		var left_alone := false
		for p in range(1, 25):
			if p != s["from"] and p != to and int(me[p]) == 1:
				left_alone = true
		if not left_alone:
			return "It moves a lone checker with the least risk of a hit."
	if to <= 6:
		return "It brings a checker into your home board."
	if int(s["from"]) >= 19:
		return "It starts your furthest checker on its way home."
	var blot_risk := _hit_chance(opp, to)
	if blot_risk < 0.15:
		return "It moves forward where the computer is unlikely to hit."
	return "It makes progress and keeps your checkers close together."
