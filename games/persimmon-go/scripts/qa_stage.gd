extends RefCounted
## QA hooks for the play screen: stages a named moment of a real game, for tests and
## tools/qa_shot.gd. Every staged game is played through the same taps a person makes (the
## computer's moves come from ai.gd), so the captures show reachable states only.
## Modes: launch, ghost, take, mid, nell_pass, dead, counting, count_done, win, lose, two, position,
## position_answered, position_solved, shelf, menu, help, hint, why. Options follow "+": day,
## dusk, large, contrast, or a language code, as in "mid+dusk+large+de".

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Problems = preload("res://scripts/problems.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")

const QA_PLAYOUTS := 300  # Ines' budget while staging, so it is quick
const POSITION_QA := 12  # the position the staged position modes open


## Sets up a fresh game with a seed: against Otis (or `level`), or two players, no head start.
static func reset(h, seed_no: int, level: String = "steady", two: bool = false) -> void:
	h.instant = true
	h.data["two"] = two
	h.data["level"] = level
	h.data["head"] = 0
	h.data["one_tap"] = false
	h.data["game_no"] = seed_no
	h.data["me"] = 0
	h.data["log"] = []
	h.data["counted"] = false
	h.data["mode"] = "game"
	h.new_game()


## Plays `count` moves for the side to move as `level` would. A pass is a pass.
static func play(h, count: int, level: String = "steady") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3 + int(h.data["game_no"])
	for _i in count:
		if not h.my_turn():
			return
		var p: int = AI.choose(h.st, level, rng, h.flow.computer.search, QA_PLAYOUTS)
		if p == R.PASS:
			h.flow.pass_turn()
			continue
		h.tap_point(p)
		h.tap_point(p)


## The computer's answer is taken by hand: the QA stage decides it, like the thread would.
static func computer_plays(h, code: int) -> void:
	h.new_epoch()
	h.flow.answered(h.epoch, code)


## Two passes in a row from the position: the count opens with its proposal. The passes are
## put down directly, because instant play would otherwise answer the first pass with a move.
static func to_count(h) -> void:
	if h.my_turn():
		h.st = R.play(h.st, R.PASS)
		h.clear_marks()
	if h.computers_turn():
		computer_plays(h, R.PASS)


static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["day", "dusk"]:
			h.data["look"] = o
			redo = true
		elif o == "large":
			Display.set_large_text(true)
		elif o == "contrast":
			Display.set_high_contrast(true)
		elif I18n.is_known(o):
			h.data["lang"] = o
			redo = true
	if redo:
		h.rebuild()
	Display.apply(h)
	h.instant = true
	if mode == "launch":
		return
	_stage(h, mode)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


static func _stage(h, mode: String) -> void:
	match mode:
		"ghost", "place":
			reset(h, 4)
			_plies(h, 24)
			_ghost_centre(h)
		"take":
			_take_position(h)
		"mid":
			reset(h, 4)
			_plies(h, 24)
		"nell_pass":
			h.data["level"] = "gentle"
			reset(h, 4)
			play(h, 6)
			if h.my_turn():
				var rng := RandomNumberGenerator.new()
				rng.seed = 9
				h.st = R.play(h.st, AI.choose(h.st, "gentle", rng, h.flow.computer.search, QA_PLAYOUTS))
				computer_plays(h, R.PASS)
		"dead", "counting":
			_close_game(h)
			_add_lost_pair(h)
			if mode == "counting" and not h.dead.is_empty():
				h.count.tap(h.dead[0])
		"count_done":
			_close_game(h)
			h.count.count_now(func() -> void: h.data["counted"] = true)
			h.render()
		"win", "lose":
			_finish(h, mode == "win")
		"two":
			reset(h, 8, "steady", true)
			play(h, 14)
		"position", "position_answered", "position_solved":
			_position(h, mode)
		"shelf":
			h.sheets.open_shelf()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
		"hint", "why":
			reset(h, 4)
			play(h, 7)
			h.flow.hint()
			if mode == "why":
				h.sheets.open_help()
		_:
			reset(h, 1)


## Otis (black) against Ines (white, low playouts) for `n` plies, then to the side that is the
## player's turn. The moves are placed directly; the screen is then shown as it stands.
static func _plies(h, n: int, white_level: String = "sharp") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + int(h.data["game_no"])
	var done := 0
	while done < n and not h.st["counting"]:
		var level := "steady" if int(h.st["turn"]) == 0 else white_level
		var p: int = AI.choose(h.st, level, rng, h.flow.computer.search, 60)
		if p == R.PASS:  # a staged moment is a fight, not a count: play any legal point instead
			var legal: Array = R.legal_moves(h.st)
			if legal.is_empty():
				break
			p = int(legal[rng.randi() % legal.size()])
		h.st = R.play(h.st, p)
		done += 1
	if int(h.st["turn"]) != int(h.me) and not h.st["counting"]:
		h.st = R.play(h.st, AI.choose(h.st, "steady", rng, h.flow.computer.search, 60))
	h.clear_marks()
	h.persist()


## A ghost in the middle of the fight: a legal point with three or more breaths and no capture,
## nearest the centre of the board.
static func _ghost_centre(h) -> void:
	var best := -1
	var best_d := INF
	for p in R.legal_moves(h.st):
		var pv: Dictionary = R.preview(h.st, p)
		if (pv["breaths"] as Array).size() < 3 or not (pv["takes"] as Array).is_empty():
			continue
		var d := Vector2(p % R.N - 4, p / R.N - 4).length()
		if d < best_d:
			best_d = d
			best = p
	if best >= 0:
		h.ghost = best
		h.render()


## A plain fight staged by hand: three white stones with one breath left, black around them, and
## the ghost on that breath. Placing there takes all three.
static func _take_position(h) -> void:
	reset(h, 4)
	var black := [30, 31, 32, 48, 49, 50, 38]
	var white := [39, 40, 41]
	h.st = R.from_position(black, white, 0)
	h.clear_marks()
	h.persist()
	h.ghost = 42
	h.render()


## A ghost on a point that takes at least `min_takes` stones. Seeds are tried until one is found.
static func _find_capture(h, min_takes: int) -> void:
	for s in range(4, 24):
		reset(h, s)
		_plies(h, 30, "steady")
		var best := -1
		var most := 0
		for p in R.legal_moves(h.st):
			var takes: int = (R.preview(h.st, p)["takes"] as Array).size()
			if takes > most:
				most = takes
				best = p
		if most >= min_takes:
			h.ghost = best
			h.render()
			return


## Plays seeds until the game ends with the wanted winner (you when `you_win`).
static func _finish(h, you_win: bool) -> void:
	for s in 40:
		reset(h, 2 + s)
		_to_end(h)
		h.count.count_now(h._count_done)
		if (h.winner() == h.me) == you_win:
			return


## Two white stones set by hand into black's area: the computers take such stones before they
## pass, people usually leave them, and the count then proposes them.
static func _add_lost_pair(h) -> void:
	var owner: Array = R.count(h.st["board"], [], 0)["owner"]
	for p in R.CELLS - 1:
		if p % R.N < R.N - 1 and h.st["board"][p] == 0 and h.st["board"][p + 1] == 0 and owner[p] == 1:
			var stones := [[], [], []]
			for q in R.CELLS:
				(stones[int(h.st["board"][q])] as Array).append(q)
			h.st = R.play(R.play(R.from_position(stones[1], stones[2] + [p, p + 1], 0), R.PASS), R.PASS)
			h.count.begin()
			return


## A close game played to its own end that black wins.
static func _close_game(h) -> void:
	for s in range(4, 60):
		reset(h, s)
		_to_end(h)
		var c: Dictionary = R.count(h.st["board"], h.dead, 0)
		if float(c["margin"]) < 12.0 and int(c["winner"]) == 0:
			return


## Otis against Otis until both pass by themselves; the game's own count then opens.
static func _to_end(h) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + int(h.data["game_no"])
	while not h.st["counting"]:
		h.st = R.play(h.st, AI.choose(h.st, "steady", rng, h.flow.computer.search, 60))
	h.clear_marks()
	h.count.begin()
	h.persist()


static func _position(h, mode: String) -> void:
	if Problems.count() == 0:
		return
	var i: int = mini(POSITION_QA, Problems.count() - 1)
	h.pos_play.open(i)
	if mode == "position_answered":
		for p in R.legal_moves(h.st):
			if not Problems.works(i, h.st, p):
				h.commit(p)
				return
	elif mode == "position_solved":
		var p2: int = Problems.hint(i, h.st)
		while p2 >= 0:
			h.commit(p2)
			p2 = Problems.hint(i, h.st) if Problems.status(i, h.st) == "play" else -1
