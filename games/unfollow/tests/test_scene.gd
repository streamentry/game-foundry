extends SceneTree
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	TranslationServer.set_locale("en")  # tests assert English text
	call_deferred("run_checks")

func run_checks() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.model.elapsed == 0.0 and not game.started, "clock waits for first action")
	check(game.release_button.disabled, "empty release disabled")
	game.begin_walk()
	game.model.add_npc(game.model.player)
	for i in 45:
		game._physics_process(1.0 / 60.0)
	check(game.model.followers > 0 and not game.release_button.disabled, "conversion enables release")
	game.release_group()
	check(game.model.freed > 0 and game.wave_time > 0.0, "release creates visual feedback")
	check(game.release_button.disabled and game.model.recovery > 0.0, "recovery blocks repeated release")
	game.toggle_pause()
	var elapsed: float = game.model.elapsed
	game._physics_process(1.0)
	check(game.paused and game.model.elapsed == elapsed and game.pace_button.visible, "pause freezes simulation and exposes controls")
	game.toggle_pace()
	game.toggle_motion()
	game.toggle_sound()
	check(game.model.gentle and game.reduced_motion and not game.audio.enabled, "accessibility settings apply")
	check(game.finish_button.visible, "pause offers voluntary end")
	game.finish_walk()
	check(game.model.finished() and not game.paused, "voluntary end shows recap")
	check(game.restart_button.visible and game.release_button.disabled, "end offers replay")
	game.restart()
	check(not game.started and not game.paused and game.model.elapsed == 0.0 and game.model.freed == 0, "restart clears session")
	check(game.model.gentle and game.reduced_motion and not game.audio.enabled, "settings survive replay")
	game.queue_free()
	await process_frame
	print("UNFOLLOW scene failures: ", failures)
	quit(1 if failures else 0)
