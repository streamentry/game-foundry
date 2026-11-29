extends SceneTree
## Scene checks at 320x568: screen flow (sessions, unlock-on-clear, failure and hints,
## resume) and touch gestures. Gestures are injected as InputEventScreenTouch and
## InputEventScreenDrag onto the courtyard; the courtyard must receive them, a grab
## or strike must happen, and no ScrollContainer may scroll.

const Catalog = preload("res://scripts/note_catalog.gd")
const Rules = preload("res://scripts/note_rules.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")

var checks: int = 0
var failures: int = 0
var vp: SubViewport = null
var app: Control = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	Progress.delete_all()


func _mount() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	vp = SubViewport.new()
	vp.size = Vector2i(320, 568)
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	app = packed.instantiate()
	vp.add_child(app)


func _unmount() -> void:
	app.queue_free()
	vp.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	_cleanup()
	_mount()
	await process_frame
	await process_frame
	_check_screens()
	_check_hint_thresholds()
	app._dismiss_howto()
	expect(not app.howto_layer.visible, "Got it closes the first-run panel")
	await _check_clear_then_next()
	await _check_failure_and_hint()
	await _check_gestures()
	await _check_resume()
	_check_toast_hides()
	await _unmount()
	_cleanup()
	print("Note & Dissolve scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


# --- Screens -----------------------------------------------------------------

func _check_screens() -> void:
	expect(app.label_buttons.size() == 5, "five name buttons are built")
	for label in Catalog.ALL:
		var b: Button = app.label_buttons[label]
		expect(b.custom_minimum_size.y >= 56.0, "name button %s is at least 56 px tall" % label)
	expect(app.board != null and app.board.is_in_group("board"), "courtyard is in the board group")
	expect(String(app.board.accessibility_name) != "", "courtyard has an accessible name")
	expect(app.pace_buttons.size() == 2 and app.text_buttons.size() == 3, "settings offer two paces and three text sizes")
	expect(app.howto_layer.visible, "first run shows the how-to panel over the courtyard")
	expect(String(app.session_label.text) == "Session 1 of 60", "the first session is session 1 of 60")
	expect(not app.board.is_in_group("primary") and app.action_button.is_in_group("primary"),
		"the action button is a primary control")
	app._show_page("sessions")
	expect(app.select_buttons.size() == Sessions.COUNT, "the session list has every session")
	var open_count: int = 0
	for b in app.select_buttons:
		if not (b as Button).disabled:
			open_count += 1
	expect(open_count == 1, "only the first session is open on a fresh save")
	expect((app.select_buttons[1] as Button).disabled, "session 2 is locked until session 1 clears")
	expect(String((app.select_buttons[1] as Button).text).find("locked") >= 0, "a locked session says so in its text")
	app._show_page("play")


func _check_hint_thresholds() -> void:
	app.progress["fails"] = {}
	app.session_index = 0
	expect(app._hint_text() == "", "no hint before any failure")
	Progress.add_fail(app.progress, 0)
	expect(app._hint_text() == "", "no hint after one failure")
	Progress.add_fail(app.progress, 0)
	expect(app._hint_text() == Copy.HINT_QUESTION, "after two failures the hint is a question")
	Progress.add_fail(app.progress, 0)
	expect(app._hint_text() == Copy.HINT_PLAIN, "after three failures the hint is plainer")
	app.progress["fails"] = {}


## Unlock-on-clear: a note that empties the courtyard clears the session, opens the next.
func _check_clear_then_next() -> void:
	var state: Dictionary = app.state
	state["thoughts"] = [{"id": 901, "label": Catalog.REMEMBERING, "gen": 0, "angle": 0.4, "radius": 60.0}]
	state["next"] = (state["schedule"] as Array).size()
	state["clutter"] = 0
	state["next_id"] = 902
	app.refresh()
	app.label_buttons[Catalog.REMEMBERING].pressed.emit()
	expect(Rules.is_clear(app.state), "naming the last thought clears the session")
	expect(int(app.progress["cleared"]) == 1, "clearing session 1 is saved")
	expect(app._action == "next" and app.action_button.text == "Next session", "the action becomes Next session after a clear")
	expect(Progress.load_saved()["cleared"] == 1, "the cleared count is on disk")
	app._show_page("sessions")
	expect(not (app.select_buttons[1] as Button).disabled, "clearing session 1 unlocks session 2")
	app._show_page("play")
	app.action_button.pressed.emit()
	expect(String(app.session_label.text) == "Session 2 of 60", "Next session starts session 2")


func _check_failure_and_hint() -> void:
	for attempt in range(2):
		app._on_restart_pressed()
		var state: Dictionary = app.state
		state["clutter"] = Rules.CLUTTER_LIMIT - 1
		state["thoughts"] = [{"id": 950, "label": Catalog.REMEMBERING, "gen": 0, "angle": 0.0, "radius": 20.0}]
		state["next"] = (state["schedule"] as Array).size()
		state["next_id"] = 951
		app.advance(0.25)
		expect(Rules.is_over(app.state) and not Rules.is_clear(app.state), "a full centre ends the session as a failure")
		expect(app.message_label.text == Copy.MSG_FAILED, "a failed session says so")
	expect(Progress.fails_for(app.progress, 1) == 2, "two failures of one session are counted")
	expect(app._action == "restart", "after a failure the action is Start again")
	app._on_restart_pressed()
	expect(app.hint_label.visible and app.hint_label.text == Copy.HINT_QUESTION,
		"after two failures the question hint shows when the session starts again")
	app.progress["fails"] = {}
	app._on_restart_pressed()
	expect(not app.hint_label.visible, "no hint once the failure count is cleared")
	app._on_session_pressed(0)
	expect(String(app.session_label.text) == "Session 1 of 60", "an earlier cleared session can be replayed")


# --- Gestures ----------------------------------------------------------------

func _touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = pressed
	vp.push_input(ev)


func _drag(pos: Vector2, relative: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	ev.relative = relative
	vp.push_input(ev)


func _on_screen(local: Vector2) -> Vector2:
	return app.board.get_global_transform_with_canvas() * local


func _place(gold: bool) -> Dictionary:
	var state: Dictionary = app.state
	for thought in state["thoughts"]:
		var group: String = Catalog.group_of(String(thought["label"]))
		if (group == Catalog.GROUP_CRAVING) == gold and group != Catalog.GROUP_NEUTRAL:
			return {"id": int(thought["id"]), "at": _on_screen(app.board.screen_point(int(thought["id"])))}
	return {}


func _hand_board() -> void:
	var state: Dictionary = Rules.new_session(Sessions.session(0), Rules.PACE_SLOW)
	state["ring"] = 96.0
	state["next"] = (state["schedule"] as Array).size()
	state["next_id"] = 10
	state["thoughts"] = [
		{"id": 1, "label": Catalog.WANTING, "gen": 0, "angle": 0.0, "radius": 150.0},
		{"id": 2, "label": Catalog.ANGER, "gen": 0, "angle": PI, "radius": 150.0},
	]
	app.state = state
	app.board.select_none()
	app.refresh()


func _scrolls(node: Node, out: Array) -> Array:
	if node is ScrollContainer:
		out.append(node)
	for child in node.get_children():
		_scrolls(child, out)
	return out


func _check_gestures() -> void:
	app._show_page("play")
	_hand_board()
	await process_frame
	await process_frame
	var scrolls: Array = _scrolls(app, [])
	var start: Dictionary = {}
	for s in scrolls:
		start[s] = (s as ScrollContainer).scroll_vertical
	expect(app.board.get_global_rect().position.y >= 0.0 and app.board.get_global_rect().end.y <= 568.0,
		"the courtyard is fully on screen at 320x568 without scrolling")
	expect(app.board.size.x > 200.0 and app.board.size.y > 200.0, "courtyard has room for gestures")

	# A tap on a red thought selects it; nothing is struck yet.
	var red: Dictionary = _place(false)
	var created: int = int(app.state["created"])
	var received: int = app.board.events_received
	_touch(red["at"], true)
	_touch(red["at"], false)
	expect(app.board.events_received - received >= 2, "the courtyard received the tap")
	expect(app.board.selected_id == int(red["id"]), "a tap on a red thought selects it")
	expect(int(app.state["created"]) == created, "selecting does not strike")
	expect(app.message_label.text == Copy.MSG_SELECTED, "a selected red thought explains Push away")
	expect(not app.action_button.disabled, "Push away is enabled once a red thought is selected")

	# Push away strikes the selected thought exactly like a swipe.
	app.action_button.pressed.emit()
	expect(int(app.state["created"]) == created + 2, "Push away splits the selected red thought")
	expect(app.board.selected_id == -1 and app.action_button.disabled, "Push away clears the selection")

	# A swipe across a red thought strikes it.
	red = _place(false)
	created = int(app.state["created"])
	received = app.board.events_received
	_touch(red["at"], true)
	_drag(red["at"] + Vector2(0, -20), Vector2(0, -20))
	_drag(red["at"] + Vector2(0, -60), Vector2(0, -40))
	_touch(red["at"] + Vector2(0, -60), false)
	expect(app.board.events_received - received >= 4, "the courtyard received the swipe touches and drags")
	expect(int(app.state["created"]) == created + 2, "a swipe across a red thought strikes it")

	# Hold a gold thought briefly: progress rises, no grab.
	var gold: Dictionary = _place(true)
	created = int(app.state["created"])
	_touch(gold["at"], true)
	await create_timer(0.15).timeout
	var first: float = app.board.hold_progress()
	await create_timer(0.2).timeout
	var second: float = app.board.hold_progress()
	expect(first > 0.0 and second > first, "hold progress rises while a gold thought is held")
	_touch(gold["at"], false)
	expect(int(app.state["created"]) == created, "a short press does not grab")

	# Hold long enough: grab.
	gold = _place(true)
	created = int(app.state["created"])
	_touch(gold["at"], true)
	await create_timer(0.9).timeout
	_touch(gold["at"], false)
	expect(int(app.state["created"]) == created + 2, "holding a gold thought past the hold time grabs it")
	expect(float(app.state["held"]) > 0.0, "a grab adds the fading held number")

	# Drag away from a gold thought: cancelled, no grab.
	gold = _place(true)
	created = int(app.state["created"])
	_touch(gold["at"], true)
	_drag(gold["at"] + Vector2(40, 0), Vector2(40, 0))
	await create_timer(0.8).timeout
	_touch(gold["at"] + Vector2(40, 0), false)
	expect(int(app.state["created"]) == created, "dragging away from a gold thought cancels the hold")

	for s in scrolls:
		expect((s as ScrollContainer).scroll_vertical == start[s],
			"no ScrollContainer scrolled during courtyard gestures (%s)" % s.name)

	# Sensitivity control: scroll positions can change, so the check above can see scrolling.
	app._show_page("sessions")
	await process_frame
	var sessions_scroll: ScrollContainer = app.pages["sessions"]
	sessions_scroll.scroll_vertical = 120
	await process_frame
	expect(sessions_scroll.scroll_vertical != 0, "control: a page scroll position is observable")
	sessions_scroll.scroll_vertical = 0
	app._show_page("play")


func _check_resume() -> void:
	app._show_page("play")
	_hand_board()
	app._persist_run()
	var seed_before: int = int(app.state["seed"])
	var run: Dictionary = Progress.load_saved()["run"]
	expect(not run.is_empty(), "the in-progress run is saved")
	app.queue_free()
	await process_frame
	app = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	await process_frame
	await process_frame
	expect(int(app.state["seed"]) == seed_before, "reopening the app resumes the same session")
	expect(app.message_label.text == Copy.MSG_RESUMED, "a resumed session says so")


## The message toast sits over the top of the courtyard, so it must hide itself.
func _check_toast_hides() -> void:
	app._set_message("Test message")
	expect(app.toast.visible, "a new message shows the toast")
	app._age_toast(app.TOAST_SECONDS * 0.5)
	expect(app.toast.visible, "the toast stays while it is fresh")
	app._age_toast(app.TOAST_SECONDS)
	expect(not app.toast.visible, "the toast hides itself after TOAST_SECONDS")
