extends Node
## Debug builds only: with QA_AUTOPLAY=<n>, plays n of your steps by sending real touches to
## the points, then writes user://qa_autoplay_done.txt. Used by
## tools/godot_ios_sim_check.sh. A release build never creates this node.

const AI = preload("res://scripts/ai.gd")
const R = preload("res://scripts/rules.gd")
const MARKER := "user://qa_autoplay_done.txt"
const MAX_WAIT := 20.0

var host = null


static func wanted() -> int:
	var raw := OS.get_environment("QA_AUTOPLAY").strip_edges()
	return clampi(raw.to_int(), 0, 200) if OS.is_debug_build() and raw.is_valid_int() else 0


func _ready() -> void:
	_play.call_deferred()


func _play() -> void:
	await get_tree().create_timer(1.0).timeout
	host.problems.leave()  # a problem is left first: this plays the game you left
	var made := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	while made < wanted() and not R.is_over(host.st):
		var waited := 0.0
		while not host.my_turn() and not R.is_over(host.st) and waited < MAX_WAIT:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		if not host.my_turn():
			break
		var before: int = host.st["log"].size()
		var found: Dictionary = AI.choose(host.st, "steady", rng)
		if found["steps"].is_empty():
			break
		var code: int = found["steps"][0]
		if R.kind(code) == "move":
			_touch(R.from(code))
			await get_tree().create_timer(0.2).timeout
		_touch(R.to(code))
		await get_tree().create_timer(0.3).timeout
		if host.st["log"].size() == before:
			break  # a touch that played nothing is a failure, not something to retry
		made += 1
	var file := FileAccess.open(MARKER, FileAccess.WRITE)
	if file != null:
		file.store_string("moves=%d" % made)
	print("QA_AUTOPLAY_DONE moves=%d" % made)


func _touch(e: int) -> void:
	var f: Control = host.board.points[e]
	var at: Vector2 = host.get_viewport().get_final_transform() * f.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = down
		ev.position = at
		Input.parse_input_event(ev)
