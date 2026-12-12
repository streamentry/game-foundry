extends SceneTree
const DT := 1.0 / 60.0
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

## Walks the player into a crowd until at least one person follows (capped).
func gather(game) -> void:
	game.begin_walk()
	for i in 5:
		game.model.add_npc(game.model.player)
	for i in 600:
		if game.model.followers > 0:
			return
		game._physics_process(DT)

func _initialize() -> void:
	TranslationServer.set_locale("en")
	var scene: PackedScene = load("res://main.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)

	# Failed release: nothing to let go of, so no vibration.
	game.begin_walk()
	game.release_group()
	check(game.haptic_requests.is_empty(), "failed release requests no haptic")

	# Successful release: one soft vibration.
	game.restart()
	gather(game)
	check(game.model.followers > 0, "crowd gathered for release")
	game.release_group()
	check(game.haptic_requests == [25], "successful release requests one 25 ms haptic")

	# Recovery: an immediate second release is refused, so no extra vibration.
	game.release_group()
	check(game.haptic_requests == [25], "refused release during recovery adds no haptic")

	# Reduced effects: no vibration even on a successful release.
	game.restart()
	game.reduced_motion = true
	gather(game)
	check(game.model.followers > 0, "crowd gathered with reduced effects")
	game.release_group()
	check(game.haptic_requests.size() == 1, "reduced effects suppress haptic")

	# Paused: release is ignored, so no vibration.
	game.restart()
	game.reduced_motion = false
	gather(game)
	check(game.model.followers > 0, "crowd gathered before pause")
	game.paused = true
	game.release_group()
	check(game.haptic_requests.size() == 1, "paused release adds no haptic")

	game.free()
	await process_frame
	print("UNFOLLOW feel failures: ", failures)
	quit(1 if failures else 0)
