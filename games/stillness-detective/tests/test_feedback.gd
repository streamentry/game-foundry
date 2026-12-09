extends SceneTree
## Feedback checks for Stillness Detective: every sound clip exists and loads,
## the sound and vibration switches are honoured, unknown events do nothing, and
## a solve buzzes longer than a clue.

const Feedback = preload("res://scripts/feedback.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_clips()
	await _check_play()
	print("Stillness Detective feedback: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_clips() -> void:
	for event in Feedback.EVENTS.keys():
		var path: String = Feedback.sound_path(String(event))
		expect(FileAccess.file_exists(path), "the %s clip exists at %s" % [event, path])
		expect(load(path) is AudioStream, "the %s clip loads as an AudioStream" % event)
	expect(Feedback.sound_path("no_such_event") == "", "an unknown event has no clip")


func _check_play() -> void:
	var host := Node.new()
	root.add_child(host)
	await process_frame

	var silent: Dictionary = Feedback.play("clue", host, false, true)
	expect(silent["sound"] == "", "sound off plays nothing")
	expect(silent["vibrate_ms"] == 18, "sound off still vibrates for a clue")

	var quiet: Dictionary = Feedback.play("solve", host, false, false)
	expect(quiet["sound"] == "" and quiet["vibrate_ms"] == 0, "sound and vibration off do nothing")

	var still: Dictionary = Feedback.play("clue", host, true, false)
	expect(still["sound"] == "res://assets/sfx/chime.wav", "sound on plays the chime for a clue")
	expect(still["vibrate_ms"] == 0, "vibration off returns zero milliseconds")

	var clue: Dictionary = Feedback.play("clue", host, true, true)
	expect(clue["sound"] == "res://assets/sfx/chime.wav" and clue["vibrate_ms"] == 18,
		"a clue plays the chime and vibrates 18 ms")
	var solve: Dictionary = Feedback.play("solve", host, true, true)
	expect(solve["sound"] == "res://assets/sfx/solve.wav" and solve["vibrate_ms"] == 60,
		"a solve plays the solve sound and vibrates 60 ms")
	expect(int(solve["vibrate_ms"]) > int(clue["vibrate_ms"]), "a solve buzzes longer than a clue")

	var wrong: Dictionary = Feedback.play("wrong", host, true, true)
	expect(wrong["sound"] == "res://assets/sfx/error.wav" and wrong["vibrate_ms"] == 0,
		"a wrong answer plays the error sound with no vibration")
	var next: Dictionary = Feedback.play("next", host, true, true)
	expect(next["sound"] == "res://assets/sfx/page.wav" and next["vibrate_ms"] == 0,
		"next case plays the page sound with no vibration")

	var unknown: Dictionary = Feedback.play("launch", host, true, true)
	expect(unknown == {"sound": "", "vibrate_ms": 0}, "an unknown event does nothing")

	var players: int = 0
	for child in host.get_children():
		if child is AudioStreamPlayer:
			players += 1
	expect(players == 1, "one AudioStreamPlayer serves every event")
	## Stop playback and drop the stream so the audio server releases it before exit.
	for child in host.get_children():
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()
			(child as AudioStreamPlayer).stream = null
	host.free()
	## Let the audio server drop the finished playback before the test quits.
	await create_timer(0.5).timeout
