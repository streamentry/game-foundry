extends RefCounted
## The count: the computer proposes the stones that cannot be saved, a tap on a group toggles
## it, "Count" plays the fill from the corners while both numbers rise, and the result is kept.
## host is main.gd. The rules and the area count are in rules.gd; the proposal in ai.gd.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Computer = preload("res://scripts/computer.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const PROPOSAL_PLAYOUTS := 120

var host = null
var thread: Thread = null  # the proposal is being worked out
var looking := false  # the proposal of dead stones is not ready yet
var running := false  # the fill animation is playing
var finish_cb: Callable = Callable()


func _init(h) -> void:
	host = h


## Empties the count: no proposal, no owners.
func reset() -> void:
	running = false
	host.dead = []
	host.owners = []
	host.score_t = 1.0


## The count starts: propose the dead stones, then show the owners of the points.
func begin() -> void:
	var st: Dictionary = host.st
	var seed := hash([int(host.data["game_no"]), st["log"]])
	host.hint_point = -1
	host.ghost = -1
	host.warn = ""
	host.note = ""
	host.data["proposed"] = false  # saved, so a proposal cut short is worked out again
	if host.instant or not OS.has_feature("threads"):
		host.dead = AI.estimate_dead(st, seed, PROPOSAL_PLAYOUTS)
		host.data["proposed"] = true
		_recount()
		host.persist()
		host.render()
		return
	# The proposal takes a moment on a phone: it runs on a thread, the screen says so meanwhile.
	looking = true
	host.busy = "count"
	host.render()
	var snapshot: Dictionary = st.duplicate(true)
	var mine: int = host.epoch
	var worker := Thread.new()
	thread = worker
	worker.start(func() -> void:
		var found: Array = AI.estimate_dead(snapshot, seed, PROPOSAL_PLAYOUTS)
		_proposed.call_deferred(mine, found, worker))


func _proposed(mine: int, found: Array, worker: Thread) -> void:
	if mine != host.epoch or worker != thread:
		return  # the game was replaced; stop() has already joined this thread
	worker.wait_to_finish()
	thread = null
	looking = false
	host.busy = ""
	host.dead = found
	host.data["proposed"] = true
	_recount()
	host.persist()
	host.render()


## Cancels a proposal in progress and waits for its thread.
func stop() -> void:
	if thread != null:
		thread.wait_to_finish()
		thread = null
	looking = false
	cancel_fill()


## The fill is dropped and nothing is recorded; "Count" can be pressed again.
func cancel_fill() -> void:
	running = false
	finish_cb = Callable()
	host.score_t = 1.0


## A count that was in progress when the game was left: its proposal is kept as it was.
func resumed() -> void:
	_recount()
	host.render()


## A tap on a stone toggles its whole group between alive and taken off.
func tap(p: int) -> void:
	if running:
		skip()
		return
	var st: Dictionary = host.st
	if st["board"][p] == R.EMPTY:
		host.refuse(I18n.t("Tap a stone to change its group."))
		return
	var stones: Array = R.group(st["board"], p)["stones"]
	var dead: Array = host.dead.duplicate()
	if p in dead:
		dead = dead.filter(func(s: int) -> bool: return not s in stones)
	else:
		for s in stones:
			if not s in dead:
				dead.append(s)
	host.dead = dead
	host.warn = ""
	Feedback.play("tap", host)
	_recount()
	host.persist()
	host.render()


## "Count": the fill plays from the corners, then the result is shown. A tap skips the fill.
func count_now(done: Callable) -> void:
	running = true
	finish_cb = done
	host.warn = ""
	host.note = ""
	host.render()  # the other buttons rest while the board fills
	host.board.animate_fill(host.instant, _filled)


func _filled() -> void:
	if not running:
		return
	running = false
	host.score_t = 1.0
	finish_cb.call()


## A tap during the fill: everything is shown at once.
func skip() -> void:
	if not running:
		return
	host.board.stop()
	host.score_t = 1.0
	_filled()


## The fill has moved on: the numbers in the bowls follow it.
func progress(t: float) -> void:
	host.score_t = t


func _recount() -> void:
	var st: Dictionary = host.st
	host.owners = R.count(st["board"], host.dead, int(st["head"]))["owner"]


## The totals of each side, as the result sheet explains them.
func summary() -> Dictionary:
	var st: Dictionary = host.st
	var board: Array = st["board"]
	var count := R.count(board, host.dead, int(st["head"]))
	var stones := [0, 0]
	var surrounded := [0, 0]
	for p in R.CELLS:
		var v: int = board[p]
		if v != R.EMPTY and not p in host.dead:
			stones[v - 1] += 1
	for side in 2:
		var owned := 0
		for p in R.CELLS:
			if count["owner"][p] == side + 1:
				owned += 1
		surrounded[side] = owned - stones[side]
	var totals := [float(count["black"]), float(count["white"])]
	return {"stones": stones, "surrounded": surrounded, "totals": totals, "winner": int(count["winner"]),
		"margin": float(count["margin"])}


## Totals to show in the bowls during and after the count, scaled by the fill.
func shown_total(side: int) -> float:
	var s := summary()
	return float(s["totals"][side]) * host.score_t
