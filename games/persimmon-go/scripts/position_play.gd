extends RefCounted
## Small positions on the play screen. A move that does not work is played, then answered on the
## board by the reply that defeats it, and one factual sentence says why. Undo takes both back.
## The positions and their answers are in problems.gd; host is main.gd.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const GameFlow = preload("res://scripts/game_flow.gd")

var host = null


func _init(h) -> void:
	host = h


## The number of a position within its chapter, counted from 1 in the order of the list.
static func number_of(i: int) -> int:
	var ch: int = Problems.chapter_of(i)
	var n := 0
	for j in range(i + 1):
		if Problems.chapter_of(j) == ch:
			n += 1
	return n


## Opens position i (0..count-1) and shows it, with its own saved log.
func open(i: int) -> void:
	host.new_epoch()
	host.data["mode"] = "position"
	host.data["pos"] = i
	host.data["pos_log"] = []
	host.pos_index = i
	host.position_solved = false
	host.count.reset()
	host.st = Problems.start(i)
	host.clear_marks()
	host.persist()
	host.render()


## The state of the open position, rebuilt from its log. Falls back to the start if the log fails.
static func state_of(i: int, log: Array) -> Dictionary:
	var st: Dictionary = Problems.replay(i, log) if not log.is_empty() else {}
	return st if not st.is_empty() else Problems.start(i)


## A legal stone on a position point, after the placing rules in game_flow.gd.
func commit(p: int) -> void:
	var i: int = host.pos_index
	var st: Dictionary = host.st
	if Problems.status(i, st) != "play":
		host.refuse(I18n.t("This line is over. Undo takes it back." if Problems.status(i, st) == "failed" else "Solved. Next, or look at the board."))
		return
	var works: bool = Problems.works(i, st, p)
	var mover: int = st["turn"]
	var next: Dictionary = R.play(st, p)
	if next == st:
		host.refuse(Words.refusal(R.why_not(st, p)))
		return
	_show(p, next, mover)
	host.data["pos_log"].append(p)
	if works and Problems.status(i, host.st) == "solved":
		_solved()
		return
	if int(host.st["turn"]) == 1:
		_answer(i, works)
		if works and Problems.status(i, host.st) == "solved":  # the Save chapter: White's tries are over
			_solved()
			return
	elif not works:
		host.note = I18n.t("Undo takes it back.")
	host.persist()
	host.render()


## The reply that defeats a wrong move (or the next answer of the problem) is played on the board.
func _answer(i: int, works: bool) -> void:
	var before: Dictionary = host.st
	var reply: int = Problems.answer(i, before)
	var next: Dictionary = R.play(before, reply)
	if next == before:
		host.warn = I18n.t("No reply here. Undo takes it back.")
		return
	var mover: int = before["turn"]
	_show(reply, next, mover)
	host.data["pos_log"].append(reply)
	if not works:
		var why: Dictionary = Problems.why_failed(i, before, reply)
		var yours: bool = Problems.chapter_of(i) in [2, 4]
		var gone: bool = next["board"][int(Problems.LIST[i]["mark"])] == R.EMPTY
		var kind := str(why["kind"])
		if kind == "taken" and yours and not gone:
			kind = "dead"  # another stone was taken; the marked ones are still there, and lost
		host.note = Words.why_failed(kind, int(why["breaths"]), yours)


## The move's stones are shown leaving the board; the board is redrawn from the new state.
func _show(p: int, next: Dictionary, mover: int) -> void:
	var taken := GameFlow.captured(host.st["board"], next["board"])
	host.st = next
	host.clear_marks()
	host.board.play_move(p, taken, 2 - mover, host.instant)
	Feedback.play("chime" if not taken.is_empty() else "place", host)


func _solved() -> void:
	var i: int = host.pos_index
	if not i in host.data["solved"]:
		host.data["solved"].append(i)
		host.data["solved"].sort()
	host.position_solved = true
	host.note = ""
	host.persist()
	host.render()
	Feedback.play("solve", host)
	host.celebrate()


## Takes back the last move of the player and the reply after it.
func undo() -> void:
	var log: Array = host.data["pos_log"]
	if log.is_empty():
		return
	var last := log.size() - 1
	var keep := last - 1 if last % 2 == 1 else last
	var i: int = host.pos_index
	host.new_epoch()
	host.position_solved = false
	host.st = state_of(i, log.slice(0, keep))
	host.data["pos_log"] = log.slice(0, keep)
	host.clear_marks()
	host.persist()
	host.render()


func hint() -> void:
	var i: int = host.pos_index
	if Problems.status(i, host.st) != "play":
		host.refuse(I18n.t("This line is over. Undo takes it back."))
		return
	var p: int = Problems.hint(i, host.st)
	if p < 0:
		return
	host.hint_point = p
	host.hint_h = {"p": p, "kind": "look"}
	host.hint_why = I18n.t("This is the move that works here. Play it and see how White answers.")
	host.ghost = -1
	host.warn = ""
	host.note = ""
	host.render()


## The first position after `from` that is not solved yet, going round, or -1 when all are done.
func next_unsolved(from: int = -1) -> int:
	var total: int = Problems.count()
	for k in total:
		var i := (from + 1 + k) % total
		if not i in host.data["solved"]:
			return i
	return -1
