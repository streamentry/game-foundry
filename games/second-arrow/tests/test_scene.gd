extends SceneTree
## Scene checks for The Second Arrow: screens, controls, copy, hints, text size,
## accessible names, and touch on the ridge board (taps reach the game; drags
## over the board never scroll the page).

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const Milestones = preload("res://scripts/milestones.gd")

const OVERLAY_SIZES: Array = [
	Vector2i(320, 568), Vector2i(375, 812), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366),
	Vector2i(568, 320), Vector2i(812, 375), Vector2i(896, 414), Vector2i(1024, 768), Vector2i(1366, 1024),
]
const PANEL_MAX: float = 0.9
const TARGET_MIN: float = 48.0
const PHONE_WIDTH: int = 414
const PHONE_HEIGHT: int = 896
const TOUCH_SPACER: float = 1400.0
const SCROLL_BY: float = 150.0
const DRAG_STEPS: int = 6
const DRAG_DISTANCE: float = 120.0
const GUARD: int = 4000
const STEP: float = 0.25

var checks: int = 0
var failures: int = 0
var app: Node


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		print("The Second Arrow scene: %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	root.size = Vector2i(PHONE_WIDTH, PHONE_HEIGHT)
	app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	_check_copy()
	_check_first_run()
	_check_buttons_are_neutral()
	_check_start_and_settings()
	_check_reduce_motion()
	await _check_high_contrast()
	await _check_overlay_geometry()
	await _check_card_fit()
	_check_buttons_and_names()
	_check_hints()
	await _check_touch()
	_check_stage_flow()
	_check_win_reward()
	app.queue_free()
	await process_frame
	_cleanup()
	print("The Second Arrow scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## A won stage shows a win tier: the ridge board draws that many stones (the
## tier, not a colour), a lost or unfinished run draws none, and the win message
## names the tier. The tier lines describe the run and make no score claim.
func _check_win_reward() -> void:
	app.open_stage(1)
	var play: Control = app.page("play")
	var board: Control = play.get("_board")
	var won: Dictionary = (play.state as Dictionary).duplicate(true)
	won["status"] = Rules.STATUS_WON
	won["steadiness"] = Rules.STEADINESS_MAX
	board.call("set_state", won)
	expect(int(board.call("reward_stone_count")) == 3, "a win at full steadiness draws three ridge stones")
	won["steadiness"] = 12.0
	board.call("set_state", won)
	expect(int(board.call("reward_stone_count")) == 2, "a win at 60% steadiness draws two ridge stones")
	won["steadiness"] = 2.0
	board.call("set_state", won)
	expect(int(board.call("reward_stone_count")) == 1, "a win at 10% steadiness draws one ridge stone")
	var lost: Dictionary = won.duplicate(true)
	lost["status"] = Rules.STATUS_LOST
	board.call("set_state", lost)
	expect(int(board.call("reward_stone_count")) == 0, "a lost run draws no ridge stones")
	for tier in [1, 2, 3]:
		var line: String = Copy.tier_line(tier)
		expect(line != "" and line.find(":") > 0, "tier %d has a calm line" % tier)
		for word in ["score", "streak", "rank", "best", "points", "health", "cognitive"]:
			expect(line.to_lower().find(word) < 0, "tier %d line avoids '%s'" % [tier, word])
	expect(Copy.tier_line(0) == "", "tier 0 has no line")
	play.set("state", won)
	play.set("recorded", false)
	Milestones.clear_all()
	play.call("_record")
	var message: Label = play.get("_message")
	expect(message.text.begins_with("Stage 1 cleared. %s" % Copy.tier_line(Rules.win_tier(won))),
		"the win message names the stage and its tier line")
	expect(message.text.find("badge") < 0, "the first solved stage adds no badge line")
	Milestones.clear_all()


func _check_copy() -> void:
	var texts: Array = [Copy.HOW_TO_PLAY, Copy.CALM_LINE, Copy.RULE_LINE, Copy.HINT_QUESTION, Copy.HINT_PLAIN]
	for text in texts:
		var lower: String = str(text).to_lower()
		for word in Copy.HIDDEN_RULE_WORDS:
			expect(lower.find(str(word).to_lower()) < 0, "copy does not give away the hidden rule: '%s'" % word)
	expect(Copy.HOW_TO_PLAY.find("DISSOLVE") >= 0 and Copy.HOW_TO_PLAY.find("ABSORB") >= 0
		and Copy.HOW_TO_PLAY.find("DODGE") >= 0, "how to play names the three controls")
	expect(Copy.HIDDEN_RULE_WORDS.size() >= 10, "the hidden-rule word list has at least ten phrases")


func _check_first_run() -> void:
	var play: Control = app.page("play")
	expect(play.visible and not app.page("stages").visible, "the first screen is the play screen")
	expect(not bool(app.progress["seen_intro"]), "a fresh save has not seen the guide")
	play.call("_on_start")
	expect(play.get("_overlay").visible and play.get("_how_panel").visible and not play.running,
		"the first Start press opens How to play and waits")
	play.call("_on_got_it")
	expect(bool(app.progress["seen_intro"]) and not play.get("_overlay").visible,
		"Got it marks the guide as seen and closes it")
	expect(play.running, "Got it starts the run")
	play.call("pause_and_store")


func _check_start_and_settings() -> void:
	app.open("settings")
	var settings: Control = app.page("settings")
	expect(settings.visible, "settings opens")
	settings.call("_toggle_pace")
	expect(app.current_pace() == Progress.PACE_SLOW, "the pace setting switches to Slow")
	settings.call("_toggle_pace")
	expect(app.current_pace() == Progress.PACE_NORMAL, "the pace setting switches back to Normal")
	app.apply_text_scale(1.5)
	expect(app.theme.get_font_size("font_size", "Label") == 33, "150 percent text makes body text 33 px")
	expect(app.theme.get_font_size("font_size", "SmallLabel") >= 18, "small text is at least 18 px at 100 percent")
	settings.call("_set_text_size", 100)
	expect(int(app.progress["text_percent"]) == 100 and app.theme.get_font_size("font_size", "Label") == 22,
		"the text size choice returns to 22 px")
	settings.call("_toggle_motion")
	expect(bool(app.progress["reduce_motion"]), "reduce motion can be switched on")
	settings.call("_toggle_motion")
	app.open("play")


func _check_buttons_and_names() -> void:
	var missing: int = 0
	var nodes: Array = []
	_collect_buttons(app.page("play"), nodes)
	for button in nodes:
		var label: String = (button as Button).text.strip_edges()
		var spoken: String = str((button as Button).accessibility_name).strip_edges()
		if label == "" and spoken == "":
			missing += 1
	expect(nodes.size() >= 4 and missing == 0, "every visible play button has text or an accessible name (%d buttons)" % nodes.size())
	app.open("stages")
	var tiles: Array = []
	_collect_buttons(app.page("stages"), tiles)
	expect(tiles.size() >= Stages.STAGE_COUNT, "stage select shows every stage (%d buttons)" % tiles.size())
	app.open("play")


func _collect_buttons(node: Node, out: Array) -> void:
	if node is Button and (node as Control).is_visible_in_tree():
		out.append(node)
	for child in node.get_children():
		_collect_buttons(child, out)


func _check_hints() -> void:
	app.open_stage(2)
	var play: Control = app.page("play")
	var hint: Label = play.get("_hint")
	expect(hint.text == "" and not hint.visible, "no hint on the first attempt")
	var data: Dictionary = app.progress
	for i in range(Rules.HINT_LOSSES - 1):
		data = Progress.with_result(data, app.current_pace(), 2, false)
	app.set_progress(data)
	play.call("start", 2, app.current_pace())
	expect(hint.text == "" and not hint.visible, "no hint before the repeated losses")
	data = Progress.with_result(app.progress, app.current_pace(), 2, false)
	app.set_progress(data)
	play.call("start", 2, app.current_pace())
	expect(hint.visible and hint.text == Copy.HINT_QUESTION, "the first hint is a question after %d losses" % Rules.HINT_LOSSES)
	for i in range(Rules.PLAIN_HINT_LOSSES - Rules.HINT_LOSSES):
		data = Progress.with_result(app.progress, app.current_pace(), 2, false)
		app.set_progress(data)
	play.call("start", 2, app.current_pace())
	expect(hint.text == Copy.HINT_PLAIN, "a plainer hint comes after %d losses" % Rules.PLAIN_HINT_LOSSES)
	var clean: Dictionary = Progress.validated(app.progress)
	clean["won"] = {Progress.PACE_SLOW: [], Progress.PACE_NORMAL: []}
	clean["losses"] = {}
	app.set_progress(clean)
	app.open("play")


func _ready_ridge(play: Control) -> void:
	play.call("start", 1, Progress.PACE_NORMAL)
	play.call("_on_start")
	var guard: int = 0
	while guard < GUARD and (play.state["arrows"] as Array).is_empty():
		guard += 1
		if play.state["incoming"] and play.state["stance"] == Rules.STANCE_NONE:
			play.call("_on_absorb")
		play._process(STEP)


func _check_touch() -> void:
	app.open_stage(1)
	var play: Control = app.page("play")
	await process_frame
	await process_frame
	var board: Control = play.get("_board")
	expect(board.is_in_group("board") and board.accessibility_name != "", "the ridge board is in the board group and named")
	_ready_ridge(play)
	await process_frame
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, TOUCH_SPACER)
	play.column.add_child(spacer)
	await process_frame
	await process_frame
	play.scroll_vertical = 0

	var target: Dictionary = play.state["arrows"][0]
	var unit: float = minf(board.size.x, board.size.y) * 0.42
	var local: Vector2 = board.size * 0.5 + Rules.arrow_offset(target) * unit
	var point: Vector2 = board.get_global_rect().position + local
	var before: int = int(play.state["stats"]["dissolved"])
	_touch(point, true)
	_touch(point, false)
	await process_frame
	expect(int(play.state["stats"]["dissolved"]) == before + 1,
		"a touch on a Second Arrow on the ridge reaches the game and clears it")

	var board_rect: Rect2 = board.get_global_rect()
	play.scroll_vertical = SCROLL_BY
	await process_frame
	await process_frame
	var scroll_before: float = play.scroll_vertical
	expect(scroll_before > 0.0, "the page can scroll, so the drag test means something (offset %.1f)" % scroll_before)
	var start: Vector2 = board.get_global_rect().get_center()
	_touch(start, true)
	for i in range(1, DRAG_STEPS + 1):
		var moved := InputEventScreenDrag.new()
		moved.index = 0
		moved.position = start + Vector2(0.0, -DRAG_DISTANCE * float(i) / float(DRAG_STEPS))
		moved.relative = Vector2(0.0, -DRAG_DISTANCE / float(DRAG_STEPS))
		root.push_input(moved)
		await process_frame
	_touch(start + Vector2(0.0, -DRAG_DISTANCE), false)
	await process_frame
	expect(is_equal_approx(play.scroll_vertical, scroll_before),
		"a touch drag over the ridge board leaves the page where it was (%.1f -> %.1f)" % [scroll_before, play.scroll_vertical])
	expect(board_rect.size.y > 0.0, "the board has a real tap area")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = board.get_global_rect().get_center()
	drag.relative = Vector2(0.0, -DRAG_DISTANCE)
	var consumed_before: int = int(board.get("drags_consumed"))
	board.call("_gui_input", drag)
	expect(int(board.get("drags_consumed")) == consumed_before + 1,
		"the ridge board consumes a drag that starts on it, so the page cannot scroll")
	play.scroll_vertical = 0
	play.column.remove_child(spacer)
	spacer.queue_free()
	await process_frame
	play.call("pause_and_store")
	app.open("play")


func _touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = point
	event.pressed = pressed
	root.push_input(event)


func _check_stage_flow() -> void:
	app.open_stage(1)
	var play: Control = app.page("play")
	play.call("_on_start")
	play._process(STEP)
	expect(play.running, "Start begins the run")
	var guard: int = 0
	while guard < GUARD and not play.state["incoming"]:
		guard += 1
		play._process(STEP)
	expect(play.state["incoming"], "a First Arrow telegraphs")
	play.call("_on_absorb")
	expect(play.state["stance"] == Rules.STANCE_ABSORB, "absorb changes the incoming stance")
	play.call("_on_dodge")
	expect(play.state["stance"] == Rules.STANCE_ABSORB, "a second stance is refused")
	guard = 0
	while guard < GUARD and int(play.state["landed"]) < 1:
		guard += 1
		play._process(STEP)
	expect(int(play.state["landed"]) == 1, "the First Arrow lands even after absorb")
	var saved: Variant = app.progress.get("resume")
	expect(saved != null and int(saved["stage"]) == 1, "the run is saved for resume")
	play.call("_on_restart_stage")
	expect(not play.running and int(play.state["landed"]) == 0, "restart clears the run and waits for Start")
	play.call("_on_start")
	play.call("_on_start")
	expect(not play.running, "Pause stops the clock")
	app.open("stages")
	expect(app.page("stages").visible, "the stage list opens")
	expect(app.progress.get("resume") != null, "leaving the stage keeps the saved run")
	app.open_stage(1)
	expect(app.page("play").visible and int(play.state["landed"]) == 0 and not play.running,
		"resuming a stage keeps the saved state and waits for Start")
	app.open("play")
	_check_palette_theme()


## ABSORB and DODGE are the same control: same style, size and ink, and neither
## is pressed when a stage starts. Nothing is pre-selected.
func _check_buttons_are_neutral() -> void:
	app.open_stage(1)
	var play: Control = app.page("play")
	play.call("_new_run")
	var absorb: Button = play.get("_absorb")
	var dodge: Button = play.get("_dodge")
	expect(not absorb.button_pressed and not dodge.button_pressed, "neither ABSORB nor DODGE is pressed at stage start")
	expect(absorb.theme_type_variation == dodge.theme_type_variation,
		"ABSORB and DODGE use the same style variation")
	var absorb_fill: Color = (absorb.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	var dodge_fill: Color = (dodge.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	expect(absorb_fill == dodge_fill, "ABSORB and DODGE share the same unselected fill")
	expect(absorb.get_theme_color("font_color") == dodge.get_theme_color("font_color"),
		"ABSORB and DODGE share the same ink")
	expect(absorb.custom_minimum_size == dodge.custom_minimum_size and absorb.size_flags_horizontal == dodge.size_flags_horizontal,
		"ABSORB and DODGE have the same size and placement")
	app.open("play")


func _set_reduce_motion(on: bool) -> void:
	app.set_progress(Progress.with_settings(app.progress, int(app.progress["text_percent"]), on))


## Reduce motion is a board setting. It changes how arrows are drawn and tapped,
## never the rules: the same seeded run gives identical events with it on or off.
func _check_reduce_motion() -> void:
	app.open("settings")
	var settings: Control = app.page("settings")
	settings.call("_toggle_motion")
	expect(bool(app.progress["reduce_motion"]), "reduce motion is on after the toggle")
	app.open_stage(1)
	var play: Control = app.page("play")
	var board: Control = play.get("_board")
	expect(bool(board.get("reduce_motion")), "reduce motion on sets the board's motion flag")
	var probe: Dictionary = {"base": 0.7, "r": 0.5, "curve": 0.3, "wob": 0.1, "wph": 0.0, "a": 1.0}
	var straight: Vector2 = board.call("arrow_point", probe)
	expect(absf(straight.angle() - 0.7) < 0.0001 and absf(straight.length() - 0.5) < 0.0001,
		"with reduce motion an arrow sits on its straight approach line at the same radius")
	var with_motion: Dictionary = _seeded_run(false)
	var without_motion: Dictionary = _seeded_run(true)
	expect((with_motion["events"] as Array).size() > 20, "the seeded run actually plays (events were recorded)")
	expect(with_motion["events"] == without_motion["events"] and with_motion["stats"] == without_motion["stats"]
		and with_motion["status"] == without_motion["status"],
		"a seeded run gives identical rules events with reduce motion on and off")
	_set_reduce_motion(false)
	app.open_stage(1)
	expect(not bool(board.get("reduce_motion")), "reduce motion off clears the board's motion flag")
	app.open("settings")
	app.open("play")


## High contrast is a board setting too: it changes colours and outlines, never
## the rules. The settings button toggles it, the board draws with it on (real
## frames), and a seeded run gives identical rules events with it on or off.
func _check_high_contrast() -> void:
	app.open("settings")
	var settings: Control = app.page("settings")
	var button: Button = settings.get("_contrast_button")
	settings.call("_toggle_contrast")
	expect(bool(app.progress["high_contrast"]), "high contrast is on after the settings toggle")
	expect(button.text == "High contrast: on" and button.accessibility_name != "",
		"the high contrast button says on and has an accessible name")
	app.open_stage(1)
	var play: Control = app.page("play")
	var board: Control = play.get("_board")
	expect(bool(board.get("high_contrast")), "high contrast on sets the board's contrast flag")
	board.queue_redraw()
	await process_frame
	await process_frame
	var with_contrast: Dictionary = _seeded_run(false)
	settings.call("_toggle_contrast")
	expect(not bool(app.progress["high_contrast"]), "high contrast is off after a second toggle")
	expect(button.text == "High contrast: off", "the high contrast button says off again")
	app.open_stage(1)
	expect(not bool(board.get("high_contrast")), "high contrast off clears the board's contrast flag")
	var without_contrast: Dictionary = _seeded_run(false)
	expect(with_contrast["events"] == without_contrast["events"] and with_contrast["stats"] == without_contrast["stats"]
		and with_contrast["status"] == without_contrast["status"],
		"a seeded run gives identical rules events with high contrast on and off")
	app.open("settings")
	app.open("play")


## Plays stage 1 with the same policy: absorb each First Arrow, clear the nearest
## arrow by the rules every two seconds. Returns the final rules state.
func _seeded_run(reduce: bool) -> Dictionary:
	_set_reduce_motion(reduce)
	app.open_stage(1)
	var play: Control = app.page("play")
	play.call("_new_run")
	play.call("_on_start")
	var clock: float = 0.0
	var guard: int = 0
	while guard < GUARD and Rules.is_playing(play.state):
		guard += 1
		if play.state["incoming"] and play.state["stance"] == Rules.STANCE_NONE:
			play.call("_on_absorb")
		if clock >= 2.0:
			clock = 0.0
			play.call("_on_dissolve_nearest")
		play._process(STEP)
		clock += STEP
	return play.state


## The How to play card: centred, at most 90% of the screen each way, its text
## readable without an inner scroll at 100% text, and its dismiss button (group
## "primary", at least 48 px) fully on screen at every viewport and text size.
func _check_overlay_geometry() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	for size in OVERLAY_SIZES:
		for scale in [1.0, 1.5]:
			var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
			var vp := SubViewport.new()
			vp.size = size
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var host: Node = scene.instantiate()
			vp.add_child(host)
			for i in 3:
				await process_frame
			host.call("apply_text_scale", scale)
			host.call("open_stage", 1)
			var play: Control = host.page("play")
			play.call("_show_overlay", "how")
			for i in 4:
				await process_frame
			var card: Control = play.get("_card")
			var got_it: Button = play.get("_got_it")
			var how_scroll: ScrollContainer = play.get("_how_scroll")
			var card_rect: Rect2 = card.get_global_rect()
			var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
			expect(card_rect.size.x <= size.x * PANEL_MAX + 0.5 and card_rect.size.y <= size.y * PANEL_MAX + 0.5,
				"%s: the How to play card is at most 90%% of the screen" % tag)
			expect(card_rect.get_center().distance_to(screen.get_center()) < 1.0,
				"%s: the How to play card is centred" % tag)
			var button_rect: Rect2 = got_it.get_global_rect()
			expect(got_it.is_in_group("primary") and button_rect.size.y >= TARGET_MIN and screen.encloses(button_rect),
				"%s: the dismiss button is in group primary, at least 48 px, fully on screen" % tag)
			if scale == 1.0:
				var text: Control = how_scroll.get_child(0)
				expect(text.get_combined_minimum_size().y <= how_scroll.size.y + 0.5,
					"%s: the how-to text fits without an inner scroll (needs %.0f, has %.0f)" % [
						tag, text.get_combined_minimum_size().y, how_scroll.size.y])
			vp.queue_free()
			await process_frame


## The cards are sized to their content: at phone sizes and 100% text the How to
## play card is well under 70% of the height and its button sits right under the
## text; at 320x568 with 150% text the card stays within 90% and the button is on
## screen. The Menu card follows the same structure.
func _check_card_fit() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var cases: Array = [
		[Vector2i(390, 844), 1.0, "how"],
		[Vector2i(414, 896), 1.0, "how"],
		[Vector2i(390, 844), 1.0, "menu"],
		[Vector2i(320, 568), 1.5, "how"],
	]
	for case in cases:
		var size: Vector2i = case[0]
		var scale: float = case[1]
		var which: String = case[2]
		var tag: String = "%s %dx%d @%d%%" % [which, size.x, size.y, int(scale * 100.0)]
		var vp := SubViewport.new()
		vp.size = size
		vp.gui_embed_subwindows = true
		root.add_child(vp)
		var host: Node = scene.instantiate()
		vp.add_child(host)
		for i in 3:
			await process_frame
		host.call("apply_text_scale", scale)
		host.call("open_stage", 1)
		var play: Control = host.page("play")
		play.call("_show_overlay", which)
		for i in 4:
			await process_frame
		var card: Control = play.get("_card")
		var card_rect: Rect2 = card.get_global_rect()
		var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
		if which == "how":
			var got_it: Button = play.get("_got_it")
			var text: Control = (play.get("_how_scroll") as ScrollContainer).get_child(0)
			var text_bottom: float = text.get_global_position().y + text.get_combined_minimum_size().y
			var button_top: float = got_it.get_global_rect().position.y
			if scale == 1.0:
				expect(card_rect.size.y < size.y * 0.7,
					"%s: the card is under 70%% of the height (%.0f of %d)" % [tag, card_rect.size.y, size.y])
				expect(absf(button_top - text_bottom) <= 40.0,
					"%s: the button is within 40 px of the text (gap %.0f)" % [tag, button_top - text_bottom])
			else:
				expect(card_rect.size.y <= size.y * PANEL_MAX + 0.5 and screen.encloses(got_it.get_global_rect()),
					"%s: the card is at most 90%% and the button is on screen" % tag)
		else:
			expect(card_rect.size.y < size.y * 0.7 and screen.encloses(card_rect),
				"%s: the Menu card is under 70%% of the height and on screen (%.0f)" % [tag, card_rect.size.y])
		play.call("_hide_overlay")
		vp.queue_free()
		await process_frame


func _check_palette_theme() -> void:
	expect(app.theme != null, "the root control has the game theme")
	expect(app.theme.get_stylebox("normal", "Button") is StyleBoxFlat, "buttons use a StyleBoxFlat from the palette")
	expect(Palette.TEXT_PAIRS.size() >= 4, "the palette lists the text pairs")
