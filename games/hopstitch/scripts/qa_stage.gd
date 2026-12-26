extends RefCounted
## QA hooks for the real scene: tests, tools/qa_shot.gd and the store capture put the game in a
## named state. main.gd keeps the thin qa_* methods that call these.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const LookBack = preload("res://scripts/look_back.gd")
const I18n = preload("res://scripts/i18n.gd")

static var _lost: Dictionary = {}  # see lose_carelessly()


## A fresh game against the level, with the given number of sides.
static func reset(host: Node, seed_no: int, sides: int = 6, level: String = "steady") -> void:
	host.instant = true
	host.data["coach"] = Palette.COACH.size()
	host.data["n"] = sides
	host.data["level"] = level
	host.data["game_no"] = seed_no
	host.data["first"] = 0
	host.data["short"] = false
	host.data["lead"] = 0
	host.st = R.new_game(sides, 0)
	host.new_game()


## Plays n of your turns with the steady level's choices, then shows the path of the longest
## forward hop you have, as two taps would.
static func play_moves(host: Node, count: int) -> void:
	moves(host, count)
	aim(host, 0)


## `level` picks your moves. The gentle level is the one that misses long hops.
static func moves(host: Node, count: int, level: String = "steady") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for _i in count:
		if host.my_turn():
			if level == "gentle":  # a fresh draw each turn
				rng.seed = hash([host.data["game_no"], host.st["log"]])
			var m := AI.choose(host.st, level, rng)
			host.picked = m["from"]
			host.reach = R.moves_from(host.st, host.picked)
			host.aim = m["to"]
			host.commit()


## Shows the longest forward hop of at least `least` rows as a picked button with its path.
static func aim(host: Node, least: int) -> bool:
	if not host.my_turn():
		return false
	var best: Array = []
	var tip: int = R.point(R.goal_of(host.st, 0))[0]
	for m in R.all_moves(host.st):
		if R.distance(m[1], tip) < R.distance(m[0], tip) and (best.is_empty() or m[2].size() > best[2].size()):
			best = m
	if best.is_empty() or best[2].size() < least:
		return false
	host._drop()
	host.picked = best[0]
	host.reach = R.moves_from(host.st, host.picked)
	host.aim = best[1]
	host.render()
	return true


## A mode may carry looks in front: "day-mid", "dusk-large-help", "high-six".
static func enter(host: Node, mode: String) -> void:
	var was: bool = host.instant
	host.instant = true
	while mode.contains("-"):
		var front := mode.get_slice("-", 0)
		mode = mode.trim_prefix(front + "-")
		if front == "large":
			Display.set_large_text(true)
		elif front == "high":
			Display.set_high_contrast(true)
		elif I18n.is_known(front):
			host.sheets._set_language(front)
			host.sheets.close_sheets()
		else:
			host.data["look"] = front
			host.rebuild()
	_stage(host, mode)
	_stage_more(host, mode)
	if mode == "menu":
		host.sheets.open_menu()
	elif mode in ["help", "why"]:
		host.sheets.open_help()
	host.instant = was
	host.render()


static func _stage(host: Node, mode: String) -> void:
	match mode:
		"launch":
			reset(host, 1, 3, "gentle")
			host.data["short"] = true
			host.new_game()
			host.data["coach"] = 0
		"mid", "menu", "help":
			reset(host, 4, 3)
			moves(host, 12)
		"pick":
			reset(host, 4, 3)
			moves(host, 8)
			for hole in R.holes_of(host.st, 0):
				if R.moves_from(host.st, hole).size() > host.reach.size():
					host._drop()
					host.picked = hole
					host.reach = R.moves_from(host.st, hole)
		"aim":
			for s in 40:
				reset(host, 4 + s, 3)
				moves(host, 9 + s % 4)
				if aim(host, 5):
					break
		"hint", "why":
			reset(host, 4, 3)
			moves(host, 9)
			host.hint()


static func _stage_more(host: Node, mode: String) -> void:
	match mode:
		"trail":
			for s in 40:
				reset(host, 4 + s, 2, "sharp")
				moves(host, 8 + s % 5)
				if host.st["paths"][-1].size() >= 5:
					break
		"six":
			reset(host, 9, 6)
			moves(host, 9)
		"four":
			reset(host, 9, 4)
			moves(host, 9)
		"win", "lose":
			for s in 30:
				reset(host, 3 + s, 2, "gentle" if mode == "win" else "sharp")
				for _i in 200:
					if R.is_over(host.st):
						break
					moves(host, 1)
				if (host.st["winner"] == 0) == (mode == "win"):
					break
		"careless":
			lose_carelessly(host)
		"look_back", "practice":
			lose_carelessly(host)
			host.walk_ui.begin()
			if mode == "practice":
				host.walk_ui.play_from()


## A lost game in which a long hop of at least four stitches was missed, not yet looked back at.
## Played once, then put back, so the layout tests can ask for it in every language.
static func lose_carelessly(host: Node) -> void:
	if not _lost.is_empty():
		reset(host, 3, 3, "steady")
		host.st = _lost.duplicate(true)
		host._finish()
		return
	for s in 30:
		reset(host, 3 + s, 3, "steady")
		for _i in 200:
			if R.is_over(host.st):
				break
			moves(host, 1, "gentle")
		var turns := LookBack.turns(host.st, 0)
		var w := LookBack.widest(turns)
		if host.st["winner"] != 0 and w >= 0 and turns[w]["open"].size() >= 5:
			_lost = host.st.duplicate(true)
			return
