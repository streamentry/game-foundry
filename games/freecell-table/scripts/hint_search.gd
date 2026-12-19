extends RefCounted
## Hint search for FreeCell Table: the solver line a hint follows, its cache, and the
## one-move guess when no sure line is found. `h` is the main scene; its hint_* vars hold the state.

const R = preload("res://scripts/rules.gd")
const BUDGET := 1000  # solver steps a hint may spend looking for a sure way out (main.hint_ms caps the time)


## The next move of the last solver line, when the player has just played its first move.
static func cached_move(h) -> Dictionary:
	if h.hint_line.is_empty() or R.key(h.st) != h.hint_line_key:
		return {}
	h.hint_line = h.hint_line.slice(1)
	if h.hint_line.is_empty() or not R.can_move(h.st, h.hint_line[0]):
		h._clear_hint_line()
		return {}
	h.hint_line_key = R.key(h._settled(R.apply(h.st, h.hint_line[0])))
	return h.hint_line[0]


## Runs the solver from the current position and keeps its line. Returns the first move or {}.
static func solved_move(h) -> Dictionary:
	var k := R.key(h.st)
	if k == h.hint_fail_key:
		return {}
	h.hint_solves += 1
	var line := R.solve(R.copy(h.st), BUDGET, h.auto_home, h.hint_ms)
	if line.is_empty():
		h._clear_hint_line()
		h.hint_fail_key = k
		return {}
	h.hint_line = line
	h.hint_line_key = R.key(h._settled(R.apply(h.st, line[0])))
	return line[0]


## The best one-move guess by score. Moves that just undo the last move are passed over unless
## nothing else is legal; {} only when no move exists at all.
static func greedy(h) -> Dictionary:
	var pick := _best_guess(h, true)
	if pick.is_empty():
		pick = _best_guess(h, false)
	return pick


static func _best_guess(h, skip_last: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1000000
	var last_key := R.key(h.undo_stack[h.undo_stack.size() - 1]["state"]) if not h.undo_stack.is_empty() else ""
	for m in R.legal_moves(h.st):
		var nx := R.apply(h.st, m)
		var k := R.key(nx)
		if skip_last and k == last_key:
			continue
		var sc := R._score(nx)
		if m["to"] == "found":
			sc += 40
		if m["to"] == "cell":
			sc -= 8
		if sc > best_score:
			best_score = sc
			best = m
	return best
