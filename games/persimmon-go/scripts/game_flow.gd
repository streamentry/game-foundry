extends RefCounted
## A game against the computer or a friend on one phone: placing (ghost, then place), moves,
## passes, undo, hints and the computer's turns. Counting is in count_flow.gd; positions in
## position_play.gd. host is main.gd.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Computer = preload("res://scripts/computer.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const PLAYBACK_S := 0.4  # how long a computer move stays on screen before the next input is taken

var host = null
var computer = null  # Computer, the thread that thinks


func _init(h) -> void:
	host = h
	computer = Computer.new(h)


## A tap on a point. The first tap on a legal point puts the ghost stone there and says how
## many breaths it has; the second tap on the ghost places it. "One tap places" skips the ghost.
func tap(p: int) -> void:
	if p < 0:
		host.refuse(I18n.t("Tap where two lines cross."))
		return
	if not host.can_place():
		return
	if host.one_tap or p == host.ghost:
		var why := R.why_not(host.st, p)
		if why != "":
			host.ghost = -1
			host.refuse(Words.refusal(why))
			return
		host.commit(p)
		return
	var refused := R.why_not(host.st, p)
	host.ghost = p
	host.hint_point = -1
	host.warn = ""
	host.note = ""
	if refused != "":
		host.ghost = -1
		host.refuse(Words.refusal(refused))
		return
	Feedback.play("tap", host)
	host.render()


## A finger moving over the board moves the ghost to the nearest point; it places nothing.
func drag(p: int) -> void:
	if not host.can_place() or p == host.ghost:
		return
	var why := R.why_not(host.st, p)
	host.ghost = p if why == "" else -1
	host.hint_point = -1
	host.warn = Words.refusal(why) if why != "" else ""
	host.note = ""
	host.render()


## Places a legal stone for the side to move, then answers.
func place(p: int) -> void:
	var st: Dictionary = host.st
	var mover: int = st["turn"]
	var next: Dictionary = R.play(st, p)
	if next == st:
		host.refuse(Words.refusal(R.why_not(st, p)))
		return
	var taken := captured(st["board"], next["board"])
	host.st = next
	host.clear_marks()
	host.board.play_move(p, taken, 2 - mover, host.instant)
	Feedback.play("chime" if not taken.is_empty() else "place", host)
	host.after_change()


## Points that held a stone before and are empty now.
static func captured(before: Array, after: Array) -> Array:
	var out: Array = []
	for p in R.CELLS:
		if before[p] != R.EMPTY and after[p] == R.EMPTY:
			out.append(p)
	return out


func pass_turn() -> void:
	if not host.my_turn():
		host.refuse(I18n.t("Wait for your turn."))
		return
	var next: Dictionary = R.play(host.st, R.PASS)
	if next == host.st:
		return
	host.st = next
	host.clear_marks()
	Feedback.play("page", host)
	if next["counting"]:
		host.count.begin()
	host.after_change()


## Against the computer: back to before your last move and its reply. Two players: one step.
func undo() -> void:
	if not host.can_undo():
		return
	var keep := undo_keeps()
	host.new_epoch()
	var rebuilt: Dictionary = R.replay(int(host.st["head"]), (host.st["log"] as Array).slice(0, keep))
	if rebuilt.is_empty():
		rebuilt = R.new_game(int(host.st["head"]))
	host.st = rebuilt
	host.data["counted"] = false
	host.count.reset()
	host.clear_marks()
	host.persist()
	host.render()
	if host.computers_turn():
		start_computer()


## How many log entries Undo keeps, or -1 when there is nothing of yours to take back. "Play on" is
## not a move, and Undo never stops at a count that is already over.
func undo_keeps() -> int:
	var log: Array = host.st["log"]
	var s: Dictionary = R.new_game(int(host.st["head"]))
	var last := -1
	for i in log.size():
		var yours: bool = host.data["two"] or int(s["turn"]) == int(host.me)
		if yours and not s["counting"] and int(log[i]) != R.PLAY_ON:
			last = i
		s = R.play(s, int(log[i]))
	return last


func hint() -> void:
	if not host.my_turn():
		return
	host.ghost = -1
	host.busy = "hint"
	host.render()
	computer.start_hint(host.epoch, host.st.duplicate(true), hinted)


## The hint has been worked out, off the main thread.
func hinted(mine: int, h: Dictionary) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	host.busy = ""
	host.hint_point = int(h["p"])
	host.hint_h = h
	host.hint_why = Words.hint_why(host, h)
	host.ghost = -1
	host.warn = ""
	host.note = ""
	host.render()


## The computer's turn: chosen on a thread, shown when it arrives.
func start_computer() -> void:
	host.busy = "think"
	host.render()
	var rng := Computer.rng_for(int(host.data["game_no"]), host.st["log"])
	computer.start(host.epoch, host.st.duplicate(true), host.data["level"], rng)


## The thread's answer. Dropped if the game was replaced meanwhile.
func answered(mine: int, code: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	if not host.computers_turn():
		host.busy = ""
		host.render()
		return
	var st: Dictionary = host.st
	var mover: int = st["turn"]
	var before: Array = (st["board"] as Array).duplicate()
	var next: Dictionary = R.play(st, code)
	if next == st:
		push_error("The computer chose an illegal point: %d" % code)
		host.busy = ""
		host.render()
		return
	var taken := captured(before, next["board"])
	host.st = next
	host.clear_marks()
	host.note = _computer_note(code, taken.size())
	host.busy = "show"
	host.board.play_move(code, taken, 2 - mover, host.instant)
	Feedback.play("chime" if not taken.is_empty() else "place", host)
	if next["counting"]:
		host.count.begin()
	host.persist()
	host.render()
	if host.instant:
		played(mine)
	else:
		host.get_tree().create_timer(PLAYBACK_S).timeout.connect(played.bind(mine))


func _computer_note(code: int, takes: int) -> String:
	if code == R.PASS:
		return ""
	if takes == 0:
		return ""
	return I18n.t("%s took %d stones.") % [host.opponent(), takes] if takes > 1 else I18n.t("%s took one stone.") % host.opponent()


## The move has been shown: the next input is taken.
func played(mine: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	if not host.count.looking:  # a proposal in progress keeps the screen waiting
		host.busy = ""
	host.render()
