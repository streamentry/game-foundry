extends SceneTree
## The review request (AGENTS.md): asked only on a resting solved screen, after three boards on three
## days, once a version, and never after a touch, on leaving, or twice.

const Main = preload("res://scenes/main.tscn")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")
const FILE := "user://test_review_gate.json"

var failures := 0
var asked := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _ask() -> bool:
	asked += 1
	return true


func _solve(main: Control) -> void:
	main.vals = main.p["solution"].duplicate()
	main._after_move()
	await process_frame
	await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	var main: Control = Main.instantiate()
	root.add_child(main)
	await process_frame
	main.review = Bridge.new(FILE, _ask)
	check(main.review.load_state(), "fresh gate")
	check(not main.review_pause(), "nothing asked at launch")

	# Two earlier days with a finished board, then today's.
	var today := Bridge.local_day_ordinal()
	main.review.record_round(today - 2)
	main.review.record_round(today - 1)
	check(not main.review_pause(), "nothing asked before a board is finished today")
	await _solve(main)
	check(main.is_done() and main.review_waiting, "a finished board waits for the pause")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	main._input(touch)
	check(not main.review_pause() and asked == 0, "a touch cancels it")

	main.next_board()
	await _solve(main)
	main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not main.review_pause() and asked == 0, "leaving the app cancels it")

	main.next_board()
	await _solve(main)
	main.sheets.close_sheets()
	check(not main.review_pause() and asked == 0, "not asked once the solved screen is closed")

	main.next_board()
	await _solve(main)
	main.sheets.open_boards()
	check(not main.review_pause() and asked == 0, "not asked over another sheet")

	main.next_board()
	await _solve(main)
	var earlier: int = main.review_turn
	main.next_board()
	await _solve(main)
	check(not main.review_pause(earlier) and asked == 0, "an earlier board's timer cannot ask for a later one")
	check(main.review_waiting, "the later board keeps its own chance")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	main._input(pad)
	check(not main.review_pause() and asked == 0, "a gamepad press cancels it")

	main.next_board()
	await _solve(main)
	check(main.review_pause() and asked == 1, "asked once on a resting solved screen")
	check(not main.review_pause() and asked == 1, "never asked again for the same board")
	main.next_board()
	await _solve(main)
	check(not main.review_pause() and asked == 1, "never asked twice in one version")

	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains('version/code=%d\n' % main.RELEASE), "RELEASE rises with the store version")
	check(presets.contains('version/name="%s"' % ProjectSettings.get_setting("application/config/version")), "statistics report the store version")
	for kind in ["product_interaction", "device_id"]:
		check(presets.contains("privacy/collected_data/%s/collected=true" % kind) and presets.contains("privacy/collected_data/%s/linked_to_user=false" % kind),
			"the privacy manifest declares the usage statistics: " + kind)
	check(ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()).has("res://addons/foundry_review/plugin.cfg"), "the Android library is added to exports")
	check(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension"), "the iOS library is present")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	print("test_review failures = ", failures)
	quit(1 if failures else 0)
