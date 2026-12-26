extends RefCounted
## The computer for Persimmon Go: Nell (gentle), Otis (steady), Ines (sharp), hints and
## dead-stone estimates. Pure: no UI, no globals. Every random choice comes from the rng or the
## seed argument. The fast board and playouts are in ai_board.gd. Spec: DESIGN.md "The computer".

const R = preload("res://scripts/rules.gd")
const B = preload("res://scripts/ai_board.gd")

const LEVELS := ["gentle", "steady", "sharp"]
## Playouts for one sharp move. Calibrated on this Mac (see the report); hints use a third.
const SHARP_PLAYOUTS := 440
## For very slow phones only: the search stops here, and then the same position can get another answer.
const MAX_THINK_MS := 5000
## Level-independent safety cap: from this move on every level passes, so games always end.
const MAX_PLAY_ON := 150
const OPENING_MOVES := 20
const OPEN_GROUND := 4  # empty points in one area; with more than this Otis never passes
const EXPLORE := 1.2
const PRIOR_TEMP := 4.0
const DIRS := [-11, 11, -1, 1]
const LINE_BONUS := [-14.0, -5.0, 10.0, 6.0, 2.0]
## Score per eye gained or lost by a group round a small eye space (up to two eyes count).
const VITAL_EYE := 30.0
## Nell's share of ordinary moves that she plays without looking: any safe useful point.
const GENTLE_WANDER := 0.35


## Search state for one call. Set cancel from another thread to stop a sharp search early.
class Search extends RefCounted:
	var cancel := false
	## Playouts run by the last sharp search, and its wall time in milliseconds.
	var playouts_done := 0
	var last_ms := 0


class TreeNode extends RefCounted:
	var p := -1
	var q := -1
	## Colour that played q (0 at the root).
	var by := 0
	var prior := 0.0
	var visits := 0
	var wins := 0.0
	var dead := false
	var open := true
	var kids: Array = []


# ---------------------------------------------------------------- public API

## One move for the level: a rules point, or R.PASS. Always legal under rules.why_not.
## Playouts are used only by sharp. In counting, no point is legal and the answer is PASS.
static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator, search: Search, playouts: int = SHARP_PLAYOUTS) -> int:
	if bool(st["counting"]):
		return R.PASS
	var move_no: int = (st["log"] as Array).size()
	if move_no >= MAX_PLAY_ON:
		return R.PASS
	var legal: Array = R.legal_moves(st)
	if legal.is_empty():
		return R.PASS
	var b := _board_of(st)
	var colour := int(st["turn"]) + 1
	var settled: PackedByteArray = B.settled_map(b)
	var cands := _useful(b, legal, colour, settled)
	if cands.is_empty():
		if move_no >= OPENING_MOVES:
			return R.PASS
		cands = _not_eyes(b, legal, colour)
		if cands.is_empty():
			cands = legal
	var pick := R.PASS
	match level:
		"gentle":
			pick = _gentle(b, cands, colour, move_no, rng, settled)
		"sharp":
			pick = _sharp(b, cands, colour, move_no, playouts, search, settled)
		_:
			pick = _steady(b, cands, colour, move_no, rng, settled)
	if pick != R.PASS and R.why_not(st, pick) != "":
		pick = legal[0]
	return pick


## Stones that cannot be saved, as rules points, whole groups only. Many seeded playouts from
## the position; a group whose points mostly end up the other colour is dead, unless it has two
## real eyes (empty regions bounded only by that group).
static func estimate_dead(st: Dictionary, seed_no: int, playouts: int = 120) -> Array:
	var b := _board_of(st)
	var colour := int(st["turn"]) + 1
	var last_p: int = R.last_point(st)
	var last: int = B.QQ[last_p] if last_p >= 0 else -1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var black_hits := PackedInt32Array()
	black_hits.resize(121)
	black_hits.fill(0)
	var white_hits := PackedInt32Array()
	white_hits.resize(121)
	white_hits.fill(0)
	for i in playouts:
		var t := b.copy()
		B.playout(t, colour, last, rng)
		var own := t.owners()
		for q in 121:
			if own[q] == 1:
				black_hits[q] += 1
			elif own[q] == 2:
				white_hits[q] += 1
	var dead := []
	var seen := PackedByteArray()
	seen.resize(121)
	seen.fill(0)
	for q in 121:
		if (b.c[q] != 1 and b.c[q] != 2) or seen[q] != 0:
			continue
		var stones := B.group_cells(b, q)
		for s in stones:
			seen[s] = 1
		var mine: int = b.c[q]
		var hits := white_hits if mine == 1 else black_hits
		var opp := 0
		for s in stones:
			opp += hits[s]
		var share := float(opp) / float(stones.size() * maxi(playouts, 1))
		if share > 0.5 and B.real_eyes(b, stones, mine) < 2:
			for s in stones:
				dead.append(B.PP[s])
	return dead


## A strong point for the side to move (a third of the sharp playouts), and what it does, as
## checked on the board: take, save, press, look, or pass when passing is right.
static func hint(st: Dictionary, search: Search, playouts: int = SHARP_PLAYOUTS / 3) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var p := choose(st, "sharp", rng, search, playouts)
	return {"p": p, "kind": kind_of(st, p)}


## The kind of a move, checked on the actual result, in the order take, save, press, look.
static func kind_of(st: Dictionary, p: int) -> String:
	if p == R.PASS:
		return "pass"
	var pv: Dictionary = R.preview(st, p)
	if (pv["takes"] as Array).size() > 0:
		return "take"
	var board: Array = st["board"]
	var own: int = int(st["turn"]) + 1
	var foe := 3 - own
	var after: Array = R.play(st, p)["board"]
	var breaths: int = (pv["breaths"] as Array).size()
	for n in R.neighbours(p):
		if board[n] == own and (R.group(board, n)["breaths"] as Array).size() == 1 and breaths >= 3:
			return "save"
	for n in R.neighbours(p):
		if after[n] == foe and (R.group(after, n)["breaths"] as Array).size() == 1:
			return "press"
	return "look"


# ---------------------------------------------------------------- levels

## Otis: scores every useful point and picks among the nearly equal ones with the rng.
static func _steady(b: B.Board, cands: Array, colour: int, move_no: int, rng: RandomNumberGenerator, settled: PackedByteArray) -> int:
	var scores := _steady_scores(b, cands, colour, move_no, settled)
	var best := -INF
	for s in scores:
		best = maxf(best, float(s))
	if move_no >= OPENING_MOVES and best < 0.0 and not _open_ground(b, cands):
		return R.PASS
	var pool := []
	for i in cands.size():
		if float(scores[i]) >= best - 1.5:
			pool.append(cands[i])
	return pool[rng.randi_range(0, pool.size() - 1)]


## True while a candidate lies in an empty area too large to be the last shared points of a game.
## Edge moves score below zero early on, so the score alone must never end a game.
static func _open_ground(b: B.Board, cands: Array) -> bool:
	for p in cands:
		b.region(B.QQ[p])
		if B.group_of(b).size() > OPEN_GROUND:
			return true
	return false


## Nell: sees a group in its last breath six times in ten, sees her own danger half the time,
## never plays into capture of three stones or more, and otherwise plays near the stones.
static func _gentle(b: B.Board, cands: Array, colour: int, move_no: int, rng: RandomNumberGenerator, settled: PackedByteArray) -> int:
	for lib in _atari_groups(b, 3 - colour):
		if cands.has(lib) and rng.randf() < 0.6:
			return lib
	for lib in _atari_groups(b, colour):
		if cands.has(lib) and _safe(b, lib, colour) and rng.randf() < 0.5:
			return lib
	var wander := rng.randf() < GENTLE_WANDER
	var total := 0.0
	var pool := []
	var weights := []
	for p in cands:
		if not _safe(b, p, colour):
			continue
		var w := 1.0 if wander else _gentle_weight(b, p, colour, move_no, rng)
		pool.append(p)
		weights.append(w)
		total += w
	if pool.is_empty():
		return _steady(b, cands, colour, move_no, rng, settled)
	var r := rng.randf() * total
	for i in pool.size():
		r -= float(weights[i])
		if r <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


static func _gentle_weight(b: B.Board, p: int, colour: int, move_no: int, rng: RandomNumberGenerator) -> float:
	var q: int = B.QQ[p]
	var w := 1.0
	if _near_stone(b, q):
		w *= 3.0
	var row: int = p / 9
	var col: int = p % 9
	if move_no < 30:
		w += maxf(0.0, 4.0 - float(absi(row - 4) + absi(col - 4))) * 0.5
	if rng.randf() < 0.2 and _touch_colour(b, q, colour):
		w *= 2.0
	return w


## Ines: UCT with PUCT priors from Otis's scores, a fixed playout count, deterministic seed.
static func _sharp(b: B.Board, cands: Array, colour: int, move_no: int, playouts: int, search: Search, settled: PackedByteArray) -> int:
	var started := Time.get_ticks_usec()
	var root := TreeNode.new()
	root.open = false
	var priors := _softmax(_steady_scores(b, cands, colour, move_no, settled))
	for i in cands.size():
		var kid := TreeNode.new()
		kid.p = cands[i]
		kid.q = B.QQ[cands[i]]
		kid.by = colour
		kid.prior = float(priors[i])
		root.kids.append(kid)
	var rng := RandomNumberGenerator.new()
	rng.seed = _position_seed(b, colour)
	var done := 0
	while done < playouts and not search.cancel:
		_iterate(root, b, colour, rng)
		done += 1
		if done >= 60 and Time.get_ticks_usec() - started > MAX_THINK_MS * 1000:
			break
	search.playouts_done = done
	search.last_ms = (Time.get_ticks_usec() - started) / 1000
	return _best_kid(root)


# ---------------------------------------------------------------- scoring and helpers

## Otis's score of a useful point (higher is better). Illegal points score -1000.
static func _steady_scores(b: B.Board, cands: Array, colour: int, move_no: int, settled: PackedByteArray) -> Array:
	var out := []
	for p in cands:
		out.append(_score(b, p, colour, move_no, settled))
	return out


static func _score(b: B.Board, p: int, colour: int, move_no: int, settled: PackedByteArray) -> float:
	var q: int = B.QQ[p]
	var foe := 3 - colour
	var row: int = p / 9
	var col: int = p % 9
	var own_adj := 0
	var own_groups := 0
	var foe_groups := 0
	var atari_own: Array = []
	var pressed: Array = []
	var seen: Array = []
	for k in 4:
		var n: int = q + DIRS[k]
		var v: int = b.c[n]
		if v == 0 or v == B.BORDER:
			continue
		if v == colour:
			own_adj += 1
		if seen.has(n):
			continue
		var libs := b.flood(n)
		var size := b.ng
		for i in size:
			seen.append(b.grp[i])
		if v == colour:
			own_groups += 1
			if libs == 1:
				atari_own.append(size)
		else:
			foe_groups += 1
			if libs == 2:
				pressed.append(n)
	var touch := b.region(q)
	var region_size := b.ng
	var t := b.copy()
	var taken := t.play(q, colour)
	if taken < 0:
		return -1000.0
	var libs_after := t.flood(q)
	var size_after := t.ng
	var s := 0.0
	if taken > 0:
		s += 18.0 * float(taken) + 10.0
	if not atari_own.is_empty() and libs_after >= 2:
		for sz in atari_own:
			s += 20.0 + 4.0 * float(sz)
		if libs_after >= 3:
			s += 6.0
	if taken == 0 and libs_after == 1:
		s -= 40.0 + 8.0 * float(size_after)
	for n in pressed:
		if t.c[n] == foe and t.flood(n) == 1:
			s += 10.0 + 2.0 * float(t.ng)
	if own_groups >= 2:
		s += 6.0
	if foe_groups >= 2:
		s += 6.0
	s += 2.0 * float(mini(own_adj, 2))
	var local := (touch == 1 or touch == 2) and region_size <= B.SETTLE_MAX
	if move_no < 30 and not local:
		var line := mini(mini(row, col), mini(8 - row, 8 - col))
		if line < LINE_BONUS.size():
			s += float(LINE_BONUS[line])
		s -= 0.6 * float(absi(row - 4) + absi(col - 4))
	s += _territory(b, q, colour, move_no, settled, touch, region_size)
	return s


## Territory part of the score: settled ground is not worth filling; a small eye space is scored
## by its vital point; dame is worth a little late in the game.
static func _territory(b: B.Board, q: int, colour: int, move_no: int, settled: PackedByteArray, touch: int, region_size: int) -> float:
	var state: int = settled[q]
	if state == colour:
		return -22.0
	if state != 0:
		return -8.0
	if (touch == 1 or touch == 2) and region_size <= B.SETTLE_MAX:
		return _vital(b, q, colour)
	if touch == 3 and move_no >= 30:
		return 6.0
	return 0.0


## Eyes gained by our groups round the eye space when we play q, minus eyes lost by foe groups
## there (each side counts at most two eyes per group).
static func _vital(b: B.Board, q: int, colour: int) -> float:
	b.region(q)
	var cells := B.group_of(b)
	var after := b.copy()
	after.play(q, colour)
	var seen := {}
	var bonus := 0.0
	for cell in cells:
		for k in 4:
			var s: int = int(cell) + DIRS[k]
			var v: int = b.c[s]
			if (v != 1 and v != 2) or seen.has(s):
				continue
			var stones := B.group_cells(b, s)
			for x in stones:
				seen[x] = true
			var before := mini(2, B.real_eyes(b, stones, v))
			var now := 0
			if after.c[s] == v:
				now = mini(2, B.real_eyes(after, B.group_cells(after, s), v))
			if v == colour:
				bonus += VITAL_EYE * float(now - before)
			else:
				bonus += VITAL_EYE * float(before - now)
	return bonus


## Points that are legal, not our own eye, and not settled ground (unless they take stones).
static func _useful(b: B.Board, legal: Array, colour: int, settled: PackedByteArray) -> Array:
	var out := []
	for p in legal:
		var q: int = B.QQ[p]
		if b.is_eye(q, colour):
			continue
		if settled[q] == 0 or b.copy().play(q, colour) > 0:
			out.append(p)
	return out


static func _not_eyes(b: B.Board, legal: Array, colour: int) -> Array:
	var out := []
	for p in legal:
		if not b.is_eye(B.QQ[p], colour):
			out.append(p)
	return out


## True unless the move takes nothing and leaves its group of three or more in atari.
static func _safe(b: B.Board, p: int, colour: int) -> bool:
	var t := b.copy()
	var taken := t.play(B.QQ[p], colour)
	if taken < 0:
		return false
	var libs := t.flood(B.QQ[p])
	return taken > 0 or libs > 1 or t.ng < 3


## Lib points (rules points) of every group of the colour with exactly one breath.
static func _atari_groups(b: B.Board, colour: int) -> Array:
	var out := []
	var seen := PackedByteArray()
	seen.resize(121)
	seen.fill(0)
	for q in 121:
		if b.c[q] != colour or seen[q] != 0:
			continue
		var libs := b.flood(q)
		for i in b.ng:
			seen[b.grp[i]] = 1
		if libs == 1:
			out.append(B.PP[b.lib_at])
	return out


static func _near_stone(b: B.Board, q: int) -> bool:
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			var idx: int = q + dr * 11 + dc
			if idx < 0 or idx > 120:
				continue
			var v: int = b.c[idx]
			if v == 1 or v == 2:
				return true
	return false


static func _touch_colour(b: B.Board, q: int, colour: int) -> bool:
	for k in 4:
		if b.c[q + DIRS[k]] == colour:
			return true
	return false


static func _board_of(st: Dictionary) -> B.Board:
	var b := B.Board.new()
	var board: Array = st["board"]
	for p in 81:
		b.c[B.QQ[p]] = int(board[p])
	b.komi = R.komi(int(st["head"]))
	return b


static func _softmax(scores: Array) -> Array:
	var top := -INF
	for s in scores:
		top = maxf(top, float(s))
	var out := []
	var total := 0.0
	for s in scores:
		var e := exp((float(s) - top) / PRIOR_TEMP)
		out.append(e)
		total += e
	for i in out.size():
		out[i] = float(out[i]) / maxf(total, 1e-9)
	return out


static func _position_seed(b: B.Board, colour: int) -> int:
	var h := 17 + colour
	for q in 121:
		h = (h * 131 + b.c[q] + 7) % 2147483647
	return h


# ---------------------------------------------------------------- tree search

static func _iterate(root: TreeNode, root_board: B.Board, to_move: int, rng: RandomNumberGenerator) -> void:
	var board := root_board.copy()
	var path: Array = [root]
	var node: TreeNode = root
	var side := to_move
	while true:
		if node.open:
			_expand(node, board, side)
		var kid := _select(node)
		if kid == null:
			break
		if board.play(kid.q, side) < 0:
			kid.dead = true
			continue
		path.append(kid)
		node = kid
		side = 3 - side
		if kid.visits == 0:
			break
	var last: int = node.q if node != root else -1
	B.playout(board, side, last, rng)
	var black_won := board.score_black() > 0.0
	for n in path:
		var nd: TreeNode = n
		nd.visits += 1
		if nd.by != 0:
			var won := black_won if nd.by == 1 else not black_won
			if won:
				nd.wins += 1.0


static func _expand(node: TreeNode, board: B.Board, side: int) -> void:
	node.open = false
	for p in 81:
		var q: int = B.QQ[p]
		if board.c[q] == 0 and not board.is_eye(q, side):
			var kid := TreeNode.new()
			kid.p = p
			kid.q = q
			kid.by = side
			node.kids.append(kid)
	if node.kids.is_empty():
		return
	var w := 1.0 / float(node.kids.size())
	for kid in node.kids:
		var k: TreeNode = kid
		k.prior = w


static func _select(node: TreeNode) -> TreeNode:
	var best: TreeNode = null
	var best_v := -INF
	var root_n := sqrt(float(node.visits) + 1.0)
	for kid in node.kids:
		var k: TreeNode = kid
		if k.dead:
			continue
		var q_v: float = 0.5 if k.visits == 0 else k.wins / float(k.visits)
		var v: float = q_v + EXPLORE * k.prior * root_n / (1.0 + float(k.visits))
		if v > best_v:
			best_v = v
			best = k
	return best


## Most visited root child; ties go to the higher prior. PASS when there is no child.
static func _best_kid(root: TreeNode) -> int:
	var best: TreeNode = null
	var best_key := -INF
	for kid in root.kids:
		var k: TreeNode = kid
		if k.dead:
			continue
		var key: float = float(k.visits) + 0.5 * k.prior
		if key > best_key:
			best_key = key
			best = k
	return R.PASS if best == null else best.p
