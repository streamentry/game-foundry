extends RefCounted
## States for store pictures and screen checks, reached through the game's own moves.
## tools/qa_shot.gd calls main.qa_mode(); nothing in the game does.

const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Display = preload("res://scripts/display.gd")

const LARGE: int = 2
const MIDDLE: int = 1
const STEADY: int = 1
const DEEP: int = 2
const JOURNEY_LEVEL: int = 74
## Rectangles on the board before a hint makes a good picture.
const MIDGAME: int = 9


static func show(game: Control, mode: String) -> void:
	game.motion.reduced_motion = true
	match mode:
		"big":
			_open(game, LARGE, STEADY, 4)
			_plant(game.big_gardens, 0.6)
		"drag":
			_open(game, MIDDLE, STEADY, 2)
			var next: Array = _plant(game.big_gardens, 0.5, 6)
			var board = game.big_gardens.board
			board.show_drag(Vector2i(next[1], next[0]), Vector2i(next[1] + next[3] - 1, next[0] + next[2] - 1))
		"hint":
			_open(game, LARGE, DEEP, 3)
			_reach_a_reason(game.big_gardens)
		"flower":
			_open(game, LARGE, DEEP, 5)
			_plant(game.big_gardens, 1.0)
		"sizes":
			_open(game, MIDDLE, DEEP, 7)
			_plant(game.big_gardens, 0.35)
			game.big_gardens._toggle_choices()
		"journey":
			for i in range(JOURNEY_LEVEL):
				Milestones.record(str(i), Factory.COUNT)
			game.state["unlocked"] = JOURNEY_LEVEL
			Progress.change_level(game.state, JOURNEY_LEVEL)
			game._load_puzzle()
			var beds: Array = Factory.solution(JOURNEY_LEVEL)
			for i in range(beds.size() * 2 / 3):
				game._place(beds[i])
			game._refresh()
		"journey_flower":
			game.state["unlocked"] = JOURNEY_LEVEL
			Progress.change_level(game.state, JOURNEY_LEVEL)
			game._load_puzzle()
			for bed in Factory.solution(JOURNEY_LEVEL):
				game._lay(bed, game.board_box)
		"journey_hint":
			show(game, "journey")
			game._hint()
		"journey_drag":
			game.touch.show_drag(Vector2i(2, 0), Vector2i(0, 1))
		"journey_help":
			show(game, "journey_hint")
			game._open_help()
		"map":
			show(game, "journey")
			game._open_map()
		"large":
			Display.set_large_text(true)
			Display.set_high_contrast(true)
			_open(game, MIDDLE, STEADY, 5)
			_plant(game.big_gardens, 0.7)
	# No finger is on the screen, so no button keeps a focus ring.
	game.get_viewport().gui_release_focus()


## Opens Big gardens at one garden and waits for it to be made.
static func _open(game: Control, size: int, level: int, number: int) -> void:
	var screen = game.big_gardens
	screen.data["size"] = size
	screen.data["level"] = level
	screen._plot()["number"] = number
	screen.open()
	while screen.puzzle.is_empty():
		screen._process(0.0)


## Lays a share of the garden and returns the next rectangle of at least `least` squares.
static func _plant(screen, share: float, least: int = 1) -> Array:
	var beds: Array = screen.puzzle["solution"]
	var count: int = roundi(beds.size() * share)
	for i in range(count):
		screen._lay(beds[i])
	for i in range(count, beds.size()):
		if beds[i][2] * beds[i][3] >= least and mini(beds[i][2], beds[i][3]) > 1:
			return beds[i]
	return beds.back()


## Plays hints until one marks the squares its reason is about, and stops on it.
static func _reach_a_reason(screen) -> void:
	while not screen.is_solved():
		screen.hint()
		if screen.rects.size() >= MIDGAME and screen.board.marks.size() > 1:
			return
		screen.hint()
