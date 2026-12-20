extends RefCounted
## QA hooks for Ledger: deterministic screenshot states and the full-tray wrong page.
## main.gd forwards qa_reset, qa_play_moves and qa_mode here for the capture tools and tests.
const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")

var g: Control


func _init(owner: Control) -> void:
	g = owner


## Fresh deterministic state: a Standard practice page with this seed, coach done.
func reset(seed_value: int) -> void:
	g.boards = {}
	g.ledger = [0, 0, 0]
	g.last_practice = {}
	g.coach_step = P.COACH.size()
	g.practice_seed = seed_value + 1
	g._open("practice", 1, seed_value, "practice:1:%d" % seed_value)


## Makes up to n changing moves so the board is populated.
func play_moves(n: int) -> void:
	for _k in n:
		if g.done or g.assign.find(-1) < 0:
			break
		var b: int = g.assign.find(-1)
		var cell: Vector2i = g._blank_cell(b)
		var t: int = g._tile_for_value(g._solution_at(cell))
		if t < 0:
			break
		g.tap_cell(cell.x, cell.y)
		g.tap_tile(t)


## Screenshot states for capture tools (no effect on play).
func mode(which: String) -> void:
	g.qa_instant = true
	match which:
		"mid":
			reset(3)
			play_moves(3)
		"win":
			reset(7)
			play_moves(g.assign.size())
		"wrong":
			reset(5)
			wrong_page()
		"tough":
			reset(21)
			g.boards = {}
			g._open("practice", 2, 21, "practice:2:21")
			play_moves(2)
		"menu":
			reset(9)
			play_moves(2)
			g.sheets.open_menu(false)
		"help":
			reset(9)
			play_moves(2)
			g.hint_page()
			g.sheets.open_help(false)
		"pages":
			reset(9)
			play_moves(2)
			g.sheets.open_pages(false)


## Fills every blank with a rearrangement of the tray: the one that leaves the fewest
## lines unbalanced but at least one. A full tray cannot break exactly one line in the
## seeds tested (see README), so this shows a full page with a small number of wrong lines.
func wrong_page() -> bool:
	var base: Array = []
	for b in g.assign.size():
		base.append(g._tile_for_value(g._solution_at(g._blank_cell(b))))
		g.assign[b] = base[b]
	var best: Array = []
	var best_wrong := 1 << 20
	for perm in permutations(base):
		var wrong: int = (R.check(g.puzzle, placed_for(perm))["wrong_equations"] as Array).size()
		if wrong >= 1 and wrong < best_wrong:
			best = perm
			best_wrong = wrong
	if best.is_empty():
		return false
	g.assign = best
	g.show_marks = true
	g.selected = -1
	g.note = g._wrong_note(best_wrong)
	g._persist()
	g._render()
	return true


func permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for i in items.size():
		var rest: Array = items.duplicate()
		var head: Variant = rest[i]
		rest.remove_at(i)
		for tail in permutations(rest):
			tail.push_front(head)
			out.append(tail)
	return out


func placed_for(assignment: Array) -> Array:
	var saved: Array = g.assign
	g.assign = assignment
	var out: Array = g._placed()
	g.assign = saved
	return out
