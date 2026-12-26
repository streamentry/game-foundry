extends RefCounted
## QA hooks for the real scene: tests and the store capture put the game in a named state.
## main.gd keeps the thin qa_* methods that call these.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")


static func reset(h: Node, seed_no: int) -> void:
	h.instant = true
	h.data["coach"] = Palette.COACH.size()
	h.data["game_no"] = seed_no
	h.data["first"] = 0
	h.st = R.new_game(h.data["n"], 0)
	h.new_game()


## Plays n of your turns with a level's choices. The gentle level is the one that sometimes gives
## fields away while a safe hedge is open.
static func play_moves(h: Node, count: int, level: String = "steady") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for _i in count:
		if h.my_turn():
			if level == "gentle":  # a fresh draw each turn, or it would never slip
				rng.seed = hash([h.data["game_no"], h.st["log"]])
			h.tap_edge(AI.choose(h.st["n"], h.st["drawn"], level, rng)["edge"])


static func until(h: Node, done: Callable, level: String = "steady") -> void:
	for _i in 200:
		if done.call() or R.is_over(h.st):
			return
		play_moves(h, 1, level)


## A lost game with a costly hedge in it, finished and not yet looked back at.
static func lose_carelessly(h: Node) -> void:
	for s in 60:
		reset(h, 3 + s)
		until(h, func() -> bool: return false, "gentle")
		if R.winner(h.st) == 1 and int(h.costly_hedge().get("gave", 0)) > 1:
			return


static func enter(h: Node, mode: String) -> void:
	h.instant = true
	h.data["two"] = false
	h.data["n"] = 5
	h.data["level"] = "steady"
	h.show_lanes = false
	match mode:
		"launch":
			reset(h, 1)
			h.data["coach"] = 0
		"mid":
			reset(h, 4)
			play_moves(h, 15)
		"hint":
			reset(h, 4)
			play_moves(h, 9)
			h.hint()
		"lanes", "gift", "why":
			h.data["n"] = 6 if mode == "lanes" else 5
			h.data["level"] = "sharp"
			for s in 40:
				reset(h, 2 + s)
				until(h, func() -> bool: return not h.gift.is_empty())
				if not h.gift.is_empty():
					break
			h.show_lanes = mode == "lanes"
			if mode == "why":
				h.sheets.open_help()
		"big":
			h.data["n"] = 7
			h.data["level"] = "sharp"
			reset(h, 6)
			play_moves(h, 26)
		"dusk":
			h.data["n"] = 7
			h.data["level"] = "gentle"
			h.data["look"] = "dusk"
			reset(h, 5)
			h.rebuild()
			play_moves(h, 34)
		"two":
			h.data["two"] = true
			reset(h, 8)
			until(h, func() -> bool: return h.st["score"].min() >= 3)
		"harvest":
			h.data["n"] = 6
			h.data["level"] = "gentle"
			for s in 40:  # late in a close game, both crops sown, your turn
				reset(h, 5 + s)
				until(h, func() -> bool: return h.st["score"].min() >= 6)
				if not R.is_over(h.st) and h.my_turn() and h.st["score"][0] - h.st["score"][1] in [1, 2, 3]:
					break
		"win":
			h.data["level"] = "gentle"
			for s in 40:
				reset(h, 3 + s)
				until(h, func() -> bool: return false)
				if R.winner(h.st) == 0:
					break
		"lose":
			h.data["level"] = "sharp"
			lose_carelessly(h)
		"menu":
			reset(h, 4)
			play_moves(h, 8)
			h.sheets.open_menu()
		"help":
			reset(h, 4)
			h.sheets.open_help()
		"look_back", "practice":
			h.data["level"] = "sharp"
			lose_carelessly(h)
			h.walk_ui.look_back()
			if mode == "practice":
				h.walk_ui.play_from()
				play_moves(h, 1)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()
