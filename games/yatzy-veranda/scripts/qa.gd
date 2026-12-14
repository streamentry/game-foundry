extends RefCounted
## QA hooks for Yatzy Veranda: deterministic states for the capture tool and tests.
## Each one drives main.gd (`g`) through its own methods; nothing here changes rules.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")


## Fresh, deterministic solo Classic game with the coach finished.
static func reset(g: Control, seed_value: int) -> void:
	g.rng.seed = seed_value
	g.start_game(P.MODE_SOLO, R.CLASSIC)
	g.coach = P.COACH.size()
	g.persist()
	g.render()


## `n` full turns (roll, keep, roll, score) through the game's own methods.
static func play_moves(g: Control, n: int) -> void:
	for k in range(n):
		if g.is_over():
			break
		turn(g)


static func turn(g: Control) -> void:
	g.roll()
	if g.dice.is_empty() or g.is_over():
		return
	var keep: int = Ai.choose_hold(g.dice, 2, g.cards[g.turn], g.style, g.rng.randi())
	if keep != Ai.KEEP_ALL:
		for i in range(5):
			if ((keep >> i) & 1) == 1 and ((g.held >> i) & 1) == 0:
				g.toggle_hold(i)
		g.roll()
	var pick := Ai.best_box(g.style, g.dice, g.cards[g.turn])
	g.score_box(String(pick["box"]), true)


## Screenshot states for capture tools (no effect on play).
static func mode(g: Control, mode_name: String) -> void:
	match mode_name:
		"mid":
			reset(g, 3)
			g.roll()
			g.toggle_hold(0)
			g.toggle_hold(1)
			g.roll()
		"win", "solved":
			reset(g, 7)
			stage_win(g)
		"yatzy":
			reset(g, 13)
			g.cards[0] = {"ones": 3, "twos": 4, "fours": 12, "chance": 22}
			g.dice = [6, 6, 6, 6, 6]
			g.held = 0
			g.rolls = 1
			g.score_box("yatzy", true)
		"nordic":
			reset(g, 21)
			g.start_game(P.MODE_SOLO, R.NORDIC)
			play_moves(g, 4)
			g.roll()
		"help":
			reset(g, 5)
			play_moves(g, 2)
			g.roll()
			g.open_help()
		"two":
			reset(g, 11)
			g.start_game(P.MODE_PASS, R.CLASSIC)
			g.coach = 3
			g.roll()
			g.toggle_hold(0)
			g.render()
		"menu":
			reset(g, 9)
			play_moves(g, 2)
			g._open_menu(false)


## A believable finished Classic game (252 points, upper bonus earned).
static func stage_win(g: Control) -> void:
	g.cards[0] = {"ones": 3, "twos": 4, "threes": 9, "fours": 12, "fives": 20, "sixes": 24,
		"three_kind": 22, "four_kind": 0, "full_house": 25, "small_straight": 30,
		"large_straight": 40, "yatzy": 0, "chance": 28}
	g.cards[1] = {}
	g.turn = 0
	g.dice = []
	g.last_dice = []
	g.held = 0
	g.rolls = 0
	g.undo = {}
	g._finish()
	g.persist()
	g.render()
