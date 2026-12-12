extends SceneTree
const Crowd = preload("res://crowd.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	TranslationServer.set_locale("en")
	check(Crowd.attention_tier(0.0) == 0, "tier 0 at zero")
	check(Crowd.attention_tier(39.9) == 0, "tier 0 below 40")
	check(Crowd.attention_tier(40.0) == 1, "tier 1 at 40")
	check(Crowd.attention_tier(71.9) == 1, "tier 1 below 72")
	check(Crowd.attention_tier(72.0) == 2, "tier 2 at 72")
	check(Crowd.attention_tier(100.0) == 2, "tier 2 at 100")

	var packed: PackedScene = load("res://main.tscn")
	var game = packed.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.started = true
	game.model.release_rule = Crowd.RULE_MANUAL
	game.model.followers = 3
	game.model.recovery = 0.0
	game.notice_time = 0.0

	game.model.pressure = 71.0
	game.update_ui()
	check(game.prompt.text != "Attention is high · Let go", "no high prompt below 72")
	game.model.pressure = 72.0
	game.update_ui()
	check(game.prompt.text == "Attention is high · Let go", "high prompt at 72")

	# Sentinel: a draw that never runs leaves -1, so the checks below cannot pass vacuously.
	game.model.pressure = 50.0
	game.hatch_count = -1
	game.overlay.queue_redraw()
	await process_frame
	await process_frame
	check(game.hatch_count == 0, "no hatching below high tier (drawn count %d)" % game.hatch_count)

	game.model.pressure = 95.0
	game.hatch_count = -1
	game.overlay.queue_redraw()
	await process_frame
	await process_frame
	check(game.hatch_count > 0, "hatching in high tier (drawn count %d)" % game.hatch_count)

	check(is_equal_approx(game.attention_notch_x(), 24.0 + 672.0 * 0.72), "notch sits at high threshold")

	game.queue_free()
	await process_frame
	print("UNFOLLOW attention cue failures: ", failures)
	quit(1 if failures else 0)
