extends SceneTree
## Ripples scene: main.tscn builds its controls, and pressing them changes state.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/karma_rules.gd")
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
	_remove_save()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	expect(app.state["tick"] == 0 and not app.placed, "scene starts before the loop")
	expect(app.kind_buttons.size() == 4, "four intention buttons exist")
	expect(app.person_buttons.size() == 8, "eight villager buttons exist")
	expect(app.play_button.text == "Play", "play button reads Play")
	expect(app.place_button.custom_minimum_size.y >= 48.0, "place button is at least 48 px tall")
	expect(app.play_button.custom_minimum_size.y >= 48.0, "play button is at least 48 px tall")
	expect(not app.scene_button.disabled, "scene button is usable")

	app._on_kind("hold_insult")
	app._on_person("tobin")
	app._on_moment(1.0)
	app._on_place()
	expect(app.placed and app.state["intention"]["villager"] == "tobin", "placing one intention works")
	expect(app.place_button.disabled, "place button locks after placing")
	app._on_place()
	expect((app.state["events"] as Array).size() == 1, "second placement press is ignored")

	app._on_step()
	expect(int(app.state["tick"]) == 1, "step button advances one tick")
	app._on_pace()
	expect(app.progress["pace"] == "slow", "pace button switches to slow")
	app._on_pace()
	expect(app.progress["pace"] == "normal", "pace button switches back to normal")
	app._on_play()
	expect(app.playing, "play button starts playback")
	app._on_play()
	expect(not app.playing, "pressing play again pauses")
	app._on_scene()
	expect(app.scene_index == 1 and app.state["tick"] == 0 and not app.placed, "scene button resets to the next scene")
	app._on_scene()
	app._on_scene()
	expect(app.scene_index == 0, "scene index wraps around")
	app._new_run()
	app._on_place()
	expect(app.placed, "a restarted run accepts one placement again")

	for _i in range(Rules.LOOP_TICKS):
		app._on_step()
	expect(bool(app.state["finished"]), "stepping through the loop finishes it")
	expect(app.result_label.text.begins_with("End of the loop"), "end shows the upset count")
	expect(app.chain_box.get_child_count() >= 1, "end shows the chain list")

	app.queue_free()
	await process_frame
	_remove_save()
	print("Ripples scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _remove_save() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
