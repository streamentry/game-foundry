extends RefCounted
## Answers two questions about the deal on the table without freezing the screen:
##   ask_move  is there a way to win from here, and what is its first move?
##   ask_back  how far back is the last position that could still be won?
## A search that needs longer runs in small slices, one per frame. The solver remembers every
## dead end of the deal, so each slice goes on from where the last one stopped.

const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")

const FIRST_SLICE := 6000  # positions looked at in the frame of the tap: enough for most answers
const SLICE := 2500

signal answered

var busy := false
var line: Array = []  # a winning line from the position in question, or empty
var back_to := -1  # index in the history of the last winnable position, or -1
var lost := false  # proven: the current position cannot be won

var _solver: Solver = null
var _deal_key := ""
var _now: Dictionary = {}
var _history: Array = []
var _at := -1  # the history entry under test; the history's size stands for the position now


## Forgets the last answer and stops a running search. Known dead ends of the deal are kept.
func clear() -> void:
	busy = false
	line = []
	back_to = -1
	lost = false


## start: the deal as dealt. history: earlier positions as [{state, moves}], oldest first.
## Looks for a win from `now` first, then backwards through the history.
func ask(start: Dictionary, now: Dictionary, history: Array, at_once: bool) -> void:
	clear()
	var key := R.key(start)
	if key != _deal_key:
		_solver = Solver.new(start)
		_deal_key = key
	_now = now
	_history = history
	_at = history.size()
	busy = true
	step(1 << 40 if at_once else FIRST_SLICE)


## One slice of work. Emits `answered` when the search ends.
func step(budget: int = SLICE) -> void:
	while busy and budget > 0:
		var here: bool = _at == _history.size()
		var res := _solver.search(_now if here else _history[_at]["state"], budget)
		budget -= maxi(_solver.nodes, 1)
		if res == Solver.UNSURE:
			return
		if res == Solver.WON:
			line = _solver.line
			back_to = -1 if here else _at
			busy = false
		else:
			lost = true
			_at -= 1
			busy = _at >= 0
		if not busy:
			answered.emit()
