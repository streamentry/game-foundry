extends RefCounted
## QA hooks for Mancala Shore: fixed, seeded states for the capture tool and tests.
## Each state is reached through the game's own methods (_commit, _finish_game, ...),
## with playback and the computer's pause skipped (force_fast) so captures are stable.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
## Must match TWO in main.gd.
const TWO := 3

const COACH_DONE := 3

var g: Control


func _init(owner: Control) -> void:
	g = owner


func reset(seed_value: int) -> void:
	g.rng.seed = seed_value
	g.hold_cpu = false
	g.opponent = 0
	g.next_opponent = 0
	g.stones = 4
	g.next_stones = 4
	g.wins = [0, 0, 0]
	g.losses = [0, 0, 0]
	g.draws = [0, 0, 0]
	g.margin = [0, 0, 0]
	g.preview_pref = -1
	g.coach_step = COACH_DONE
	g._start_game()


## n human moves chosen by the Tomas search, through the real commit path.
func play_moves(n: int) -> void:
	g.force_fast = true
	for k in n:
		if g.finished or g.turn != 0 or g.busy:
			break
		var c: Dictionary = AI.choose(g.board, 0, 1, null, false)
		g._commit(int(c["pit"]))
	g.force_fast = false
	g.render()


func mode(name: String) -> void:
	g.force_fast = true
	match name:
		"mid":
			reset(3)
			play_moves(4)
		"win", "solved":
			reset(7)
			_stage_finished(1, 29, 19)
		"capture":
			reset(5)
			_stage_capture()
		"preview":
			reset(3)
			_stage_preview()
		"menu":
			reset(9)
			play_moves(2)
			g._open_menu(false)
		"help":
			reset(3)
			play_moves(2)
			g._hint()
			g.open_help()
		"two":
			_start_two(11)
			_play_both(5)
		"two_win":
			_start_two(13)
			_stage_finished(TWO, 21, 27)
	g.force_fast = false
	g.render()


## A fresh two-players-on-one-phone game (main.gd TWO).
func _start_two(seed_value: int) -> void:
	reset(seed_value)
	g.next_opponent = TWO
	g._start_game()


## n moves for whichever player is to move, each by the Tomas search, through the real commit.
func _play_both(n: int) -> void:
	for k in n:
		if g.finished or g.busy:
			break
		var c: Dictionary = AI.choose(g.board, g.turn, 1, null, false)
		g._commit(int(c["pit"]))


## A finished match against neighbour `opp`: `mine` and `theirs` stones in the stores.
func _stage_finished(opp: int, mine: int, theirs: int) -> void:
	g.opponent = opp
	var b := R.start(0)
	b[6] = mine
	b[13] = theirs
	g.board = b
	g.shown = b.duplicate()
	g.turn = 0
	g.finished = false
	g.busy = false
	g.moves = 24
	g.history.clear()
	g._finish_game()


## A position where the player's next sow captures six, and the computer's turn is held,
## so the narration and the captured board stay on screen.
func _stage_capture() -> void:
	g.board = [0, 4, 3, 4, 1, 0, 5, 5, 4, 3, 2, 5, 2, 10]
	g.shown = g.board.duplicate()
	g.turn = 0
	g.moves = 20
	g.hold_cpu = true
	g._commit(4)


func _stage_preview() -> void:
	var pick: int = R.legal(g.board, 0)[0]
	for p in R.legal(g.board, 0):
		if int(R.sow(g.board, 0, p)["last"]) == 6:
			pick = int(p)
			break
	g._on_pit(pick)
