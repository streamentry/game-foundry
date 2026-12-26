extends RefCounted
## The computer's turn, off the main thread so the screen never waits for it. ai.gd decides the
## point (or a pass); this file only runs it on a thread, makes sure the answer is still wanted
## when it arrives, and cancels a search that is no longer needed (undo, new game, language,
## leaving). Headless tests and builds without threads answer at once.

const AI = preload("res://scripts/ai.gd")
const R = preload("res://scripts/rules.gd")

const HEADLESS_PLAYOUTS := 24
const THINK_MIN := 0.45  # seconds the computer is seen to think, however fast it was

var host = null
var search := AI.Search.new()
var thread: Thread = null
var playouts := AI.SHARP_PLAYOUTS  # the budget for Ines; QA lowers it so staged games are quick


func _init(h) -> void:
	host = h
	if DisplayServer.get_name() == "headless":
		playouts = HEADLESS_PLAYOUTS  # screen tests tap thousands of times; test_ai*.gd uses the real budget


## Starts the computer's answer for `snapshot`, which is a copy of the state. `mine` is the
## epoch it was asked in; a late answer from an older epoch is dropped by the host.
func start(mine: int, snapshot: Dictionary, level: String, rng: RandomNumberGenerator) -> void:
	if host.instant or not OS.has_feature("threads"):
		host.computer_answered(mine, AI.choose(snapshot, level, rng, search, playouts))
		return
	search.cancel = false
	var started := Time.get_ticks_msec()
	var worker := Thread.new()
	thread = worker
	worker.start(func() -> void:
		var found: int = AI.choose(snapshot, level, rng, search, playouts)
		_thought.call_deferred(mine, found, started, worker))


## Works out a hint for `snapshot` on the thread and hands it to `done(mine, hint)`.
func start_hint(mine: int, snapshot: Dictionary, done: Callable) -> void:
	var budget := maxi(8, playouts / 3)
	if host.instant or not OS.has_feature("threads"):
		done.call(mine, AI.hint(snapshot, search, budget))
		return
	search.cancel = false
	var worker := Thread.new()
	thread = worker
	worker.start(func() -> void:
		var found: Dictionary = AI.hint(snapshot, search, budget)
		_hinted.call_deferred(mine, found, worker, done))


func _hinted(mine: int, found: Dictionary, worker: Thread, done: Callable) -> void:
	if mine != host.epoch or worker != thread:
		return  # stop() has already joined this thread
	worker.wait_to_finish()
	thread = null
	done.call(mine, found)


func _thought(mine: int, found: int, started: int, worker: Thread) -> void:
	if mine != host.epoch or worker != thread:
		return  # the game was replaced; stop() has already joined this thread
	worker.wait_to_finish()
	thread = null
	var wait := THINK_MIN - (Time.get_ticks_msec() - started) / 1000.0
	if wait > 0.0 and host.is_inside_tree():
		host.get_tree().create_timer(wait).timeout.connect(host.computer_answered.bind(mine, found))
	else:
		host.computer_answered(mine, found)


## Cancels a search in progress and waits for its thread to finish.
func stop() -> void:
	if thread != null:
		search.cancel = true
		thread.wait_to_finish()
		thread = null
	search.cancel = false


func busy() -> bool:
	return thread != null


## The seed of the computer's choice: the same game and steps always get the same answer.
static func rng_for(game_no: int, log: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game_no, log])
	return rng
