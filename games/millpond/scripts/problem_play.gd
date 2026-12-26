extends RefCounted
## Mill problems, the play flow: one problem on the play screen. The positions and the solver
## are in problems.gd. The game you left stays in data["log"], "first" and "fly"; a problem keeps
## its own steps in data["problem_log"] and its number in data["problem"] (-1 when none is open).
## See DESIGN.md › Mill problems.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

var host = null
var _owed := false  # the game you left has a result you have not seen yet
var _memo := {"key": "", "phase": ""}  # the phase is worked out once per state


func _init(h) -> void:
	host = h


func active() -> bool:
	return int(host.data["problem"]) >= 0


func index() -> int:
	return int(host.data["problem"])


func solved() -> Array:
	return host.data["solved"]


## The state the saved data shows: the open problem, or else the game you left.
func current() -> Dictionary:
	if active():
		var found := Problems.replay(index(), host.data["problem_log"])
		if not found.is_empty():
			return found
		host.data["problem"] = -1
		host.data["problem_log"] = []
	return normal_state()


## The game you left, from its saved steps.
func normal_state() -> Dictionary:
	return R.replay(host.data["first"], host.data["fly"], host.data["log"])


## "solved" (a pale mill closed), "refuted" (dark can stop it, or the game ended), "reply"
## (a saved step still waits for dark) or "play".
func phase_of() -> String:
	var st: Dictionary = host.st
	var key := "%d:%s:%d" % [index(), str(st["log"]), st["turn"]]
	if _memo["key"] == key:
		return _memo["phase"]
	var phase := _work_out_phase(st)
	_memo = {"key": key, "phase": phase}
	return phase


func _work_out_phase(st: Dictionary) -> String:
	if st["taking"] and st["turn"] == 0:
		return "solved"
	if R.is_over(st):
		return "refuted"
	if st["turn"] == 1:
		return "reply"
	var left := Problems.turns_left(index(), st)
	if left <= 0 or not Problems.can_force(st, left):
		return "refuted"
	return "play"


## The status line: a refused tap, the hint, or where the problem stands.
func line() -> String:
	if host.warn != "":
		return host.warn
	if not host.hint_steps.is_empty():
		return tr("Try the dashed orange mark. Tap ? for why.")
	if host.busy == "show" and phase_of() != "solved":
		return tr("%s plays.") % tr("Dark")  # the outcome is told once the answer has been seen
	match phase_of():
		"solved":
			return tr("Solved. Nothing could stop it.")
		"refuted":
			return tr("Now the other side can stop you. Tap Undo.")
	if host.st["log"].is_empty():
		return tr("Close a mill within two turns.") if int(Problems.LIST[index()]["n"]) == 2 else tr("Close a mill within three turns.")
	if Problems.turns_left(index(), host.st) >= 2:
		return tr("Two turns left. Close a mill in time.")
	return tr("Last turn. Close a mill.")


## The title's second line, and the start of the status line for screen readers.
func subtitle() -> String:
	return tr("Problem %d") % (index() + 1)


func spoken_prefix() -> String:
	return subtitle() + ". " if active() else ""


## Opens problem i. The game you left waits unchanged in the saved data.
func open(i: int) -> void:
	host._new_epoch()
	host.sheets.close_sheets()
	if not active():
		_owed = host.result_waiting or (R.is_over(host.st) and not host.data["counted"])
	host.result_waiting = false
	host.data["problem"] = i
	host.data["problem_log"] = []
	host.st = Problems.start(i)
	host._clear_marks()
	host.persist()
	host.render()
	# Off the button that brought you here: it may say something else now.
	host.board.points[R.to(R.steps(host.st)[0]) if R.phase(host.st, 0) == "place" else R.sources(host.st)[0]].grab_focus(not host.using_keys)


## Leaves the problem: the game you left comes back as it was, and resumes if the computer was due.
func leave() -> void:
	if not active():
		return
	host._new_epoch()
	host.data["problem"] = -1
	host.data["problem_log"] = []
	host.st = normal_state()
	host._clear_marks()
	host.result_waiting = false
	host.persist()
	host.render()
	host.menu_btn.grab_focus(not host.using_keys)
	if not R.is_over(host.st) or _owed:  # a result you have seen does not come up again
		host._resume()
	_owed = false


## Back on the screen with a problem open: a step saved before dark's answer gets it now.
func resume() -> void:
	if phase_of() != "reply":
		host.render()
		return
	var mid: Array = host.st["board"].duplicate()
	var reply := _take_reply()
	host.persist()
	_start_show()
	_answer_shown(host.epoch, mid, reply)


## Dark's full turn in answer to the pale step just made, applied to the state.
func _take_reply() -> Array:
	var reply := Problems.reply(host.st, Problems.turns_left(index(), host.st))
	for code in reply:
		host.st = R.play(host.st, code)
	return reply


## A pale step was made (host.st holds it). `before` is the board before it.
func after_step(before: Array, code: int, side: int) -> void:
	var mid: Array = host.st["board"].duplicate()
	var reply: Array = []
	if host.st["taking"]:
		_mark_solved()
	elif not R.is_over(host.st):
		reply = _take_reply()
	host.persist()
	_start_show()
	var mine: int = host.epoch
	host.board.play_back(before, [code], side, _answer_shown.bind(mine, mid, reply), true)


func _start_show() -> void:
	host.busy = "show"
	host.warn = ""
	host.render()


## Dark's answer is shown from the board it was made on; the screen then settles.
func _answer_shown(mine: int, mid: Array, reply: Array) -> void:
	if mine != host.epoch:
		return
	if reply.is_empty():
		_settle(mine)
		return
	host.board.play_back(mid, reply, 1, _settle.bind(mine))


func _settle(mine: int) -> void:
	if mine != host.epoch:
		return
	host.busy = ""
	host.warn = ""
	host.render()


func _mark_solved() -> void:
	var i := index()
	if not i in solved():
		var ids: Array = solved().duplicate()
		ids.append(i)
		ids.sort()
		host.data["solved"] = ids
	host.motion.celebrate(host.fx_layer, host.board.get_global_rect().get_center(), [host.pal["lime"], host.pal["wet"], host.pal["ember"]])
	Feedback.play("chime", host)


## A tap after the problem is solved or refuted. True when the tap was answered here.
func blocks_tap() -> bool:
	match phase_of():
		"solved":
			host.render()
			return true
		"refuted":
			host._refuse(tr("Now the other side can stop you. Tap Undo."))
			return true
	return false


func can_undo() -> bool:
	return host.busy == "" and phase_of() != "solved" and R.last_turn_start(host.st, 0) >= 0


## Back to just before your last turn in the problem; dark's answer goes with it.
func undo() -> void:
	var keep := R.last_turn_start(host.st, 0)
	host._new_epoch()
	host.st = Problems.replay(index(), host.st["log"].slice(0, keep))
	host._clear_marks()
	host.persist()
	host.render()


## A step that keeps the promise: the stored first step at the start, then any such step, a
## closing one first.
func hint() -> void:
	if phase_of() != "play":
		return
	var st: Dictionary = host.st
	var n := Problems.turns_left(index(), st)
	var pick := -1
	if st["log"].is_empty():
		pick = int(Problems.LIST[index()]["s"])
	else:
		var steps: Array = R.steps(st)
		var closing: Array = steps.filter(func(c: int) -> bool: return _closes(c))
		for code in closing + steps:
			if Problems.keeps(st, code, n):
				pick = code
				break
	if pick < 0:
		return
	host.sel = -1
	host.warn = ""
	host.hint_steps = [pick]
	host.hint_why = tr("After this step the other side cannot stop your mill.")
	host.render()


func _closes(code: int) -> bool:
	return R.closes_mill(host.st["board"], 0, R.from(code), R.to(code))


## The button after the board: Replay in a game, Leave in a problem, and once it is solved the next.
func again() -> void:
	if not active():
		host.show_again()
		return
	if phase_of() != "solved":
		leave()
		return
	var j := next_unsolved(index())
	if j < 0:
		host.sheets.open_shelf()
	else:
		open(j)


## The next unsolved problem after `after`, wrapping round; -1 when all are solved.
func next_unsolved(after: int) -> int:
	var n := Problems.count()
	for k in range(1, n + 1):
		var j := (after + k) % n
		if not j in solved():
			return j
	return -1


## Plays a step the way a person does: its points are tapped.
func tap_step(code: int) -> void:
	if R.kind(code) == "move":
		host.tap_point(R.from(code))
	host.tap_point(R.to(code))


## A first step that does not keep the promise, for the QA pictures. -1 when there is none.
func wrong_step() -> int:
	for code in R.steps(host.st):
		if not Problems.keeps(host.st, code, Problems.turns_left(index(), host.st)):
			return code
	return -1


## Undo, Hint and the third button follow the problem. Solved: only the next-problem button.
func refresh_buttons() -> void:
	var done := active() and phase_of() == "solved"
	host.undo_btn.visible = not done
	host.hint_btn.visible = not done
	var b: Button = host.again_btn
	if not active():
		_set_again(b, tr("Replay"), tr("Shows the other side's last turn again, step by step."), false)
		return
	b.disabled = false
	if done:
		_set_again(b, tr("Next problem"), tr("Solved. Nothing could stop it."), true)
	else:
		_set_again(b, tr("Leave"), tr("Back to your game"), false)


func _set_again(b: Button, label: String, said: String, primary: bool) -> void:
	if b.text != label:
		b.text = label
		b.accessibility_name = label
		host._fit_page()  # the words changed, so the row is measured again
	b.accessibility_description = said
	var was: bool = b.has_meta("primary") and b.get_meta("primary")
	if was == primary:
		return
	b.set_meta("primary", primary)
	var none := Color(0, 0, 0, 0)
	var pad := Vector4(12, 6, 12, 6)
	var pal: Dictionary = host.pal
	var face := Look.box(pal["reed"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad) if primary else Look.box(pal["panel"], 26, pal["soft"], 2, none, 0, Vector2.ZERO, pad)
	var hover := Look.box(pal["reed"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad) if primary else Look.box(pal["ground"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad)
	b.add_theme_stylebox_override("normal", face)
	b.add_theme_stylebox_override("hover", hover)
	var ink: Color = pal["on_reed"] if primary else pal["ink"]
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, ink)
	host._fit_page()
