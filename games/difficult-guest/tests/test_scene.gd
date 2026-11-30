extends SceneTree
## Instantiates the main scene and drives the real controls: replies, tea, menu, nights, settings,
## text scale, reduce motion, resume after restart, and touch gestures over the board (which must
## never scroll the page).

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/guest_rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _initialize() -> void:
	call_deferred("_run")


func _spawn() -> Node:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	return app


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _listen_slot(app: Node) -> int:
	for slot in range(app.options_now.size()):
		if String(app.options_now[slot]["kind"]) == "listen":
			return slot
	return 0


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	var app: Node = _spawn()
	await _frames(3)

	expect(app.reply_buttons.size() == 4, "four reply buttons exist")
	expect(app.tea_button != null and app.menu_button != null and app.next_button != null, "pour tea, menu and next exist")
	expect(app.board.is_in_group("board"), "the stall board is in group board")
	expect(app.intro.visible, "the first-run overlay shows on a first run")
	expect(app.tea_button.is_in_group("primary") and app.menu_button.is_in_group("primary"), "header controls are primary")
	app.dismiss_intro()
	expect(not app.intro.visible and bool(Progress.load_saved()["seen_intro"]), "dismissing the overlay is remembered")

	expect(Rules.current_guest(app.state) == "tomas", "night one opens with the friend")
	app.reply_buttons[_listen_slot(app)].emit_signal("pressed")
	await _frames(2)
	expect(int(app.state["beats"]) == 1, "pressing a reply advances the visit")
	expect(app.echo_label.visible and app.echo_label.text.begins_with("You said: "), "the reply is echoed above the guest's line")
	expect(app.echo_label.get_theme_font_size("font_size") >= 16, "the echo is at least 16 px")
	expect(bool(Progress.load_saved()["run"] != null), "the visit is saved after each reply")
	app.tea_button.emit_signal("pressed")
	expect(int(app.state["calm"]) == 1, "pressing pour tea stores a calm beat")
	expect(Rules.hint(app.state) == "", "no hint on a fresh run")

	app.apply_text_scale(1.5)
	await _frames(2)
	var big: int = app.reply_buttons[0].get_meta("caption").get_theme_font_size("font_size")
	app.apply_text_scale(1.0)
	await _frames(2)
	var normal: int = app.reply_buttons[0].get_meta("caption").get_theme_font_size("font_size")
	expect(big > normal and normal >= 18, "text scale rescales reply text (%d to %d px)" % [normal, big])
	expect(app.reply_buttons[0].custom_minimum_size.y >= 48.0, "reply buttons are at least 48 px tall")
	_check_visible_labels(app)
	expect(app.tea_button.custom_minimum_size.y >= 48.0 and app.menu_button.custom_minimum_size.y >= 48.0,
		"header buttons are at least 48 px tall")

	app.call("_on_motion_pressed")
	expect(not app.board.motion_enabled and bool(Progress.load_saved()["reduce_motion"]), "reduce motion turns the board's motion off and is saved")
	app.call("_on_motion_pressed")
	expect(app.board.motion_enabled, "reduce motion can be turned back on and off")

	app.call("_on_text_size_pressed")
	expect(int(Progress.load_saved()["text_percent"]) == 125, "text size cycles and is saved")
	app.call("_on_text_size_pressed")
	app.call("_on_text_size_pressed")
	expect(int(Progress.load_saved()["text_percent"]) == 100, "text size wraps back to 100 percent")

	app.call("_on_pace_pressed")
	expect(String(Progress.load_saved()["pace"]) == "slow", "typing pace toggles to slow and is saved")

	app.menu_button.emit_signal("pressed")
	expect(app.menu.visible and app.menu_night_buttons[1].disabled and not app.menu_night_buttons[0].disabled,
		"night two is locked until night one is finished")
	app.call("_close_menu")
	app.queue_free()
	await process_frame

	var resumed: Node = _spawn()
	await _frames(3)
	expect(int(resumed.state["beats"]) == 1 and int(resumed.state["calm"]) == 1, "a restart resumes mid-conversation with tea")
	expect(not resumed.intro.visible, "a restart does not show the first-run overlay again")
	resumed.queue_free()
	await process_frame
	await _touch_checks()

	await _reduce_motion_equivalence()
	await _hint_and_night_flow()

	_cleanup()
	await _frames(2)
	print("Difficult Guest scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _touch_checks() -> void:
	var host := SubViewport.new()
	host.size = Vector2i(414, 896)
	host.gui_embed_subwindows = true
	root.add_child(host)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	host.add_child(app)
	await _frames(3)
	app.dismiss_intro()
	await _frames(2)
	var board: Control = app.board
	var page: ScrollContainer = app.page_scroll
	var convo: ScrollContainer = app.convo_scroll
	var before_page: int = page.scroll_vertical
	var before_convo: int = convo.scroll_vertical
	var before_seen: int = board.gestures_seen
	var point: Vector2 = board.get_global_rect().get_center()
	var down := InputEventScreenTouch.new()
	down.position = point
	down.pressed = true
	down.index = 0
	host.push_input(down)
	await _frames(1)
	var drag := InputEventScreenDrag.new()
	drag.position = point + Vector2(0, -160)
	drag.relative = Vector2(0, -160)
	drag.index = 0
	host.push_input(drag)
	await _frames(1)
	var up := InputEventScreenTouch.new()
	up.position = point + Vector2(0, -160)
	up.pressed = false
	up.index = 0
	host.push_input(up)
	await _frames(2)
	expect(board.gestures_seen > before_seen, "touch gestures over the board reach the board")
	expect(page.scroll_vertical == before_page, "a drag over the board does not scroll the page")
	expect(convo.scroll_vertical == before_convo, "a drag over the board does not scroll the conversation")
	host.queue_free()
	await process_frame


func _reduce_motion_equivalence() -> void:
	var outcomes: Array = []
	for motion in [false, true]:
		_cleanup()
		var app: Node = _spawn()
		await _frames(3)
		app.dismiss_intro()
		if motion != bool(Progress.load_saved()["reduce_motion"]):
			app.call("_on_motion_pressed")
		var ledger: Array = []
		for _visit in range(6):
			var guard: int = 0
			while String(app.state["phase"]) != "done" and guard < 20:
				app.reply_buttons[_listen_slot(app)].emit_signal("pressed")
				guard += 1
			ledger.append(String(app.state["outcome"]))
			app.next_button.emit_signal("pressed")
		outcomes.append(ledger)
		app.queue_free()
		await process_frame
	expect(outcomes[0] == outcomes[1], "the same choices give the same results with reduce motion on and off")
	expect(outcomes[0].count("revealed") == 6, "listening through night one opens every visit")


func _hint_and_night_flow() -> void:
	_cleanup()
	var saved: Dictionary = Progress.fresh()
	saved["seen_intro"] = true
	saved["streak"] = 3
	Progress.save(saved)
	var app: Node = _spawn()
	await _frames(3)
	expect(app.hint_label.visible and app.hint_label.text == Rules.hint(app.state) and not app.hint_label.text.is_empty(),
		"the hint appears after three early exits in a row")
	app.queue_free()
	await process_frame

	_cleanup()
	saved = Progress.fresh()
	saved["seen_intro"] = true
	saved["nights_done"] = 1
	saved["night"] = 1
	Progress.save(saved)
	var night_app: Node = _spawn()
	await _frames(3)
	var visits: int = 0
	while visits < 6:
		var guard: int = 0
		while String(night_app.state["phase"]) != "done" and guard < 20:
			night_app.reply_buttons[_listen_slot(night_app)].emit_signal("pressed")
			guard += 1
		night_app.next_button.emit_signal("pressed")
		visits += 1
	expect(Rules.is_night_over(night_app.state), "night one ends after six visits")
	var night_sentence: String = Rules.tally_sentence(Rules.night_tally(night_app.state))
	expect(String(night_app.line_label.text).contains(night_sentence) and night_sentence.begins_with("Tonight "),
		"the night-over line ends with the tally sentence")
	expect(night_app.board.view["tally"].size() == 6, "the board is given one tally entry per visit")
	var board_name: String = String(night_app.board.accessibility_name)
	expect(board_name.contains("opened up") or board_name.contains("walked out") or board_name.contains("left"),
		"the board's accessible name carries the tally")
	expect(String(night_app.next_button.text) == "Start night 2", "the night-over button starts night two")
	night_app.next_button.emit_signal("pressed")
	expect(int(night_app.state["night"]) == 2 and not Rules.is_night_over(night_app.state), "night two starts")
	var on_disk: Dictionary = Progress.load_saved()
	expect(int(on_disk["night"]) == 2 and int(on_disk["nights_done"]) == 1, "the saved night and unlocks follow the play")
	expect(Dictionary(on_disk["revealed"]).size() == 6, "reveals from night one are saved")
	expect(Dictionary(on_disk["memory"]).has("corin") and Dictionary(on_disk["memory"]).has("harlan"),
		"regulars remember how night one ended")
	night_app.queue_free()
	await process_frame
	_cleanup()


## Visible reply text and accessible names never name the kind, and no label wraps mid-word.
func _check_visible_labels(app: Node) -> void:
	for button in app.reply_buttons:
		var caption: Label = button.get_meta("caption")
		var shown: String = caption.text
		var name_text: String = String(button.accessibility_name)
		expect(name_text == shown and not shown.is_empty(), "reply accessible name matches its visible text")
		for text in [shown, name_text]:
			var low: String = text.to_lower()
			expect(not low.contains("witty") and not low.contains("reactive") and not low.contains("listen:")
				and not text.begins_with("Listen"), "reply text does not name its kind: %s" % text)
	_check_wrapping(app, app)


func _check_wrapping(node: Node, root_node: Node) -> void:
	if node is Label:
		var mode: int = (node as Label).autowrap_mode
		expect(mode == TextServer.AUTOWRAP_WORD_SMART or mode == TextServer.AUTOWRAP_OFF,
			"label %s wraps at word boundaries only" % node.name)
	for child in node.get_children():
		_check_wrapping(child, root_node)
