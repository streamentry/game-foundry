extends RefCounted
## Staged states for tests, tools/qa_shot.gd and the store pictures. Everything goes through the
## game's own methods and rules; nothing here runs in normal play. `g` is main.gd.
## enter() takes a mode with options after "+": "large", "contrast" or a language code, for
## example "again+large" or "menu+de".

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const T = preload("res://scripts/i18n.gd")
const BoardView = preload("res://scripts/board.gd")
const Display = preload("res://scripts/kit/display.gd")


static func reset(g, seed_value: int) -> void:
	g.rng.seed = seed_value
	g.next_opponent = 0
	g.next_two = false
	g.qa_hold = false
	g.sheets.close_all()
	g.new_game()
	g.coach_step = P.COACH.size()
	g._persist()
	g.render()


## Plays up to n plies through the game's own tap and reply methods.
static func play_moves(g, n: int, level: int = 0) -> void:
	var held: bool = g.qa_hold
	g.qa_hold = true
	for k in n:
		if g.over:
			break
		if g.to_move == R.BONE and not g.two_player:
			g._ai_reply()
		else:
			var cell: int = AI.choose(g.board, g.to_move, level, g.rng)
			if cell < 0:
				break
			g.tap_cell(cell)
	g.qa_hold = held
	g.render()


static func enter(g, spec: String) -> void:
	var parts := spec.split("+")
	for opt in parts.slice(1):
		match opt:
			"large":
				Display.set_large_text(true)
			"contrast":
				Display.set_high_contrast(true)
			_:
				if T.is_known(opt):
					g.set_language(opt)
	_mode(g, parts[0])


static func _mode(g, mode: String) -> void:
	match mode:
		"coach":
			reset(g, 3)
			g.coach_step = 0
			g._persist()
			g.render()
		"mid":
			reset(g, 3)
			play_moves(g, 22)
		"hint", "why":
			reset(g, 3)
			play_moves(g, 14)
			g.hint()
			if mode == "why":
				g.open_help()
		"menu":
			reset(g, 9)
			play_moves(g, 6)
			g.sheets.open_menu(false)
		"help":
			reset(g, 3)
			play_moves(g, 6)
			g.hint()
			g.open_help()
		"win", "lose", "board":
			for s in range(1, 80):
				reset(g, s)
				play_moves(g, 200)
				var lead := R.count(g.board, R.INK) - R.count(g.board, R.BONE)
				if g.over and (lead < 0 if mode == "lose" else lead > 0):
					break
			if mode == "board":
				g.sheets.close_all()
		"corner":
			reset(g, 5)
			g.qa_hold = true  # the picture shows your corner, before the reply
			_stage(g, BoardView.find_position(false))
		"pass":
			reset(g, 13)
			_stage(g, BoardView.find_position(true))
		"again":
			reset(g, 4)
			stage_history(g, BoardView.find_again_history())
		"two":
			reset(g, 21)
			g.next_two = true
			g.new_game()
			play_moves(g, 26)


## A board with Ink to move, then Ink plays the found cell through the normal tap path.
static func _stage(g, found: Dictionary) -> void:
	if found.is_empty():
		return
	stage_history(g, [{"board": found["board"], "side": R.INK, "last": -1}])
	g.tap_cell(int(found["cell"]))


## Shows a recorded history as the current game (Ink to move, its last entry the position).
static func stage_history(g, hist: Array) -> void:
	if hist.is_empty():
		return
	g._new_position()
	g.history = hist
	var top: Dictionary = hist[hist.size() - 1]
	g.board = top["board"]
	g.to_move = int(top["side"])
	g.last_cell = int(top["last"])
	g.over = false
	g.render()
