extends SceneTree
## Scene checks: onboarding and hint wiring, settings, touch on the room (hold
## progress rises, gestures never scroll the page), overlays pausing play, case
## unlocks, saving and resume, and the play-state capture.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")

const MIN_TOUCH: float = 48.0
const MIN_FONT: int = 22
const TEAHOUSE_CLUES: Array = ["floor_ring", "ticking", "draft", "latch_thread", "ledger"]
const RESTING: Dictionary = {"touching": false, "focus": Content.SETTLE_ANCHOR, "eyes_closed": false}

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.LEGACY_PATH]:
		for suffix in ["", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


## Puts the main scene in a phone-sized viewport and lets it lay out.
func _mount(size: Vector2i) -> Array:
	var vp := SubViewport.new()
	vp.size = size
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	for i in range(4):
		await process_frame
	return [vp, app]


func _touch(vp: SubViewport, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = at
	event.pressed = down
	vp.push_input(event)


func _drag(vp: SubViewport, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = at
	event.relative = Vector2(0.0, -4.0)
	vp.push_input(event)


func _run() -> void:
	_cleanup()
	var parts: Array = await _mount(Vector2i(414, 896))
	var vp: SubViewport = parts[0]
	var app: Node = parts[1]
	await _check_onboarding(app)
	await _check_settings(app)
	await _check_touch(vp, app)
	await _check_overlays_and_hints(app)
	await _check_capture(app)
	await _check_unlock_and_resume(vp, app)
	vp.queue_free()
	await process_frame
	await _check_safe_area_inset()
	await process_frame
	_cleanup()
	print("Stillness Detective scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_onboarding(app: Node) -> void:
	expect(app.state["case_id"] == "teahouse", "a fresh scene opens the first case")
	expect(app.how_panel.visible, "the first run shows the how-to overlay")
	expect(app.how_dismiss.is_in_group("primary") and app.eyes_button.is_in_group("primary"),
		"the dismiss button and Close eyes are primary controls")
	expect(app.room.is_in_group("board") and app.room.accessibility_name != "", "the room is the board and is named")
	expect(app.answer_box.visible == false, "the question stays hidden until five clues")
	expect(app.eyes_button.text == "Close eyes", "Close eyes is the first label")
	var buttons: Array = app.find_children("*", "Button", true, false)
	expect(buttons.size() >= 8, "the scene builds its buttons")
	for button in buttons:
		expect((button as Button).custom_minimum_size.y >= MIN_TOUCH, "button '%s' is at least 48 px tall" % (button as Button).text)
		expect((button as Button).get_theme_font_size("font_size") >= MIN_FONT, "button '%s' text is at least 22 px" % (button as Button).text)
	app.how_dismiss.pressed.emit()
	expect(not app.how_panel.visible, "dismissing the overlay closes it")
	expect(Progress.load_saved()["seen_how_to"] == true, "dismissing the overlay is remembered")
	await process_frame


func _check_settings(app: Node) -> void:
	app._on_pace_pressed()
	expect(app.state["pace"] == "gentle" and String(app.data["pace"]) == "gentle", "the pace setting switches to Gentle")
	expect(app.pace_button.text == "Setting: Gentle" and app.pace_label.text.begins_with("Gentle:"),
		"the setting label and its explanation follow the pace")
	expect(Progress.load_saved()["pace"] == "gentle", "the pace is saved")
	app._on_pace_pressed()
	expect(app.state["pace"] == "standard", "the pace setting switches back to Standard")
	var sizes: Array = []
	for i in range(3):
		app._on_scale_pressed()
		sizes.append(app.text_scale)
	expect(sizes == [1.25, 1.5, 1.0], "text size cycles 100%, 125%, 150%")
	app._on_scale_pressed()
	expect(app.get_theme_font_size("font_size", "Label") >= 27, "the 125% text size raises the theme font")
	app.apply_text_scale(1.0)
	app._on_motion_pressed()
	expect(app.room.reduce_motion == true and Progress.load_saved()["reduce_motion"] == true,
		"reduce motion turns on, reaches the room and is saved")
	app._on_motion_pressed()
	expect(app.room.reduce_motion == false, "reduce motion turns off again")
	var trace: Array = []
	for i in range(160):
		trace.append({"touching": i % 40 < 30, "focus": Content.SETTLE_ANCHOR + Vector2(float(i % 3), 0.0), "eyes_closed": false})
	app.room.reduce_motion = true
	var with_motion_off: Dictionary = Rules.new_case(21, "standard", "teahouse")
	for sample in trace:
		with_motion_off = Rules.step(with_motion_off, 0.1, sample)["state"]
	app.room.reduce_motion = false
	var with_motion_on: Dictionary = Rules.new_case(21, "standard", "teahouse")
	for sample in trace:
		with_motion_on = Rules.step(with_motion_on, 0.1, sample)["state"]
	expect(with_motion_on == with_motion_off, "a seeded outcome is identical with reduce motion on and off")
	await process_frame


func _check_touch(vp: SubViewport, app: Node) -> void:
	app.eyes_button.set_pressed_no_signal(false)
	app.room.release_touch()
	app.how_panel.visible = false
	app.scrim.visible = false
	app.state = Rules.new_case(7, "standard", "teahouse")
	app._refresh()
	var steam: Vector2 = app.room.screen_point(app.spec["targets"]["steam"]["at"])
	_touch(vp, steam, true)
	await create_timer(0.35).timeout
	var first: float = Rules.progress_ratio(app.state, "draft")
	expect(first > 0.0, "holding on the steam shows progress (%.2f)" % first)
	await create_timer(0.35).timeout
	var second: float = Rules.progress_ratio(app.state, "draft")
	expect(second > first, "the hold progress keeps rising while the finger rests")
	expect(app.progress_bar.value > 0.0 and app.status_label.text.begins_with("Progress"),
		"the hold shows a ring on the room, a bar and a text status")
	_touch(vp, steam, false)
	await process_frame
	await process_frame
	_touch(vp, steam, true)
	await process_frame
	await process_frame
	var restarted: float = Rules.progress_ratio(app.state, "draft")
	expect(restarted < first * 0.5, "a quick second touch restarts the hold on Standard (%.3f, was %.2f)" % [restarted, first])
	_touch(vp, steam, false)
	await process_frame

	app.state = Rules.new_case(7, "standard", "teahouse")
	app._refresh()
	var scroll: ScrollContainer = app.scroll
	scroll.scroll_vertical = 40
	await process_frame
	var before: int = scroll.scroll_vertical
	var on_room: Vector2 = app.room.screen_point(Vector2(190.0, 200.0))
	_touch(vp, on_room, true)
	for i in range(6):
		_drag(vp, on_room + Vector2(0.0, -20.0 * float(i)))
		await process_frame
	_touch(vp, on_room + Vector2(0.0, -100.0), false)
	await process_frame
	expect(scroll.scroll_vertical == before, "a drag on the room does not scroll the page (%d -> %d)" % [before, scroll.scroll_vertical])
	expect(app.room._focus.y < Content.SETTLE_ANCHOR.y - 10.0, "the drag reached the room and moved the focus")
	scroll.scroll_vertical = 0
	app.room.release_touch()
	await process_frame


func _check_overlays_and_hints(app: Node) -> void:
	app.state = Rules.new_case(7, "standard", "teahouse")
	app._refresh()
	app._open_menu()
	var frozen: float = Rules.progress_ratio(app.state, "floor_ring")
	await create_timer(0.3).timeout
	expect(Rules.progress_ratio(app.state, "floor_ring") == frozen, "an open menu pauses the rules")
	app._close_overlays()

	app.state["touch_seconds"] = 59.0
	app._refresh()
	expect(not app.hint_label.visible, "no hint before about a minute of touching")
	app.state["touch_seconds"] = 61.0
	app._refresh()
	expect(app.hint_label.visible and app.hint_label.text == Copy.HINTS[0], "the first hint is the question about movement")
	app.state["touch_seconds"] = 125.0
	app._refresh()
	expect(app.hint_label.text == Copy.HINTS[1], "the later hint is plainer")
	app.state["touch_seconds"] = 0.0
	app._refresh()
	await process_frame


func _check_capture(app: Node) -> void:
	app._open_menu()
	app.capture_play_state()
	for i in range(4):
		await process_frame
	expect(not app.how_panel.visible and not app.menu_panel.visible, "the capture dismisses every overlay")
	expect(app.screen == "room" and app.spec["id"] == "teahouse", "the capture opens case 1")
	var ratio: float = Rules.progress_ratio(app.state, "floor_ring")
	expect(absf(ratio - 0.5) < 0.03, "after about four seconds of stillness the settle ring is half way (%.2f)" % ratio)
	await process_frame


func _check_unlock_and_resume(vp: SubViewport, app: Node) -> void:
	app._show_screen("cases")
	expect(app.cases_list.get_child_count() == Library.all().size(), "the case list shows every case")
	expect(not app.cases_list.get_child(0).disabled and app.cases_list.get_child(1).disabled,
		"only the first case is open at the start")
	app._show_screen("room")

	app.state = Rules.restore_case(7, "standard", "teahouse", TEAHOUSE_CLUES, false)
	app._refresh()
	expect(app.answer_box.visible, "the question appears once all five clues are in")
	var options: Array = app.state["options"]
	app._on_option_pressed(options.find("latched_inside"))
	expect(not app.state["solved"] and app.feedback_label.text.begins_with("Not quite"), "a wrong answer says not quite")
	app._on_option_pressed(options.find("blue_thread"))
	expect(app.state["solved"] and app.closing_label.visible, "the right answer solves the case and shows the closing")
	expect(app.next_button.visible, "a solved case offers the next case")
	expect((Progress.load_saved()["unlocked"] as Array).has("sleeper"), "solving case 1 unlocks case 2 on disk")
	app._on_next_pressed()
	expect(app.spec["id"] == "sleeper" and app.state["case_id"] == "sleeper", "the next case opens")
	app._show_screen("room")

	app._open_case("teahouse")
	app._on_restart_pressed()
	var still_steps: int = 0
	while not Rules.revealed_clues(app.state).has("floor_ring") and still_steps < 40:
		app._advance(0.5, RESTING)
		still_steps += 1
	expect(Rules.revealed_clues(app.state).has("floor_ring") and still_steps == 16,
		"eight seconds of stillness reveals the first clue")
	var saved: Dictionary = Progress.load_saved()
	expect(saved["cases"]["teahouse"]["revealed"] == ["floor_ring"], "the found clue is saved at once")

	var reopened: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(reopened)
	for i in range(4):
		await process_frame
	expect(Rules.revealed_clues(reopened.state) == ["floor_ring"], "a restarted app resumes with the clue kept")
	expect(reopened.notebook_label.text.contains("Ring on the boards"), "the notebook still lists the resumed clue")
	reopened.queue_free()
	await process_frame


## Regression (iOS Simulator, 2026-11-30): on a notched phone the safe-area inset
## shrinks the content after the first layout without resizing the root, and the
## room used to stay a ~20 px thumbnail. Apply an iPhone-like inset by hand and
## check the room re-fits the narrower, shorter page.
func _check_safe_area_inset() -> void:
	var parts: Array = await _mount(Vector2i(390, 844))
	var vp: SubViewport = parts[0]
	var app: Node = parts[1]
	if app.has_method("capture_play_state"):
		app.call("capture_play_state")
	for i in range(3):
		await process_frame
	var content: Control = app.content
	content.offset_top = 47.0
	content.offset_bottom = -34.0
	for i in range(6):
		await process_frame
	var room_rect: Rect2 = (app.room as Control).get_global_rect()
	expect(room_rect.size.x >= 300.0, "room fills the width after a safe-area inset (%.0f px)" % room_rect.size.x)
	expect(room_rect.size.y >= 200.0, "room keeps a playable height after a safe-area inset (%.0f px)" % room_rect.size.y)
	vp.queue_free()
	await process_frame
