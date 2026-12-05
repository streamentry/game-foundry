extends "res://scripts/page.gd"
## The play screen: one stage. The pure rules live in second_arrow_rules.gd; this
## page shows the state, forwards taps and buttons, and saves after each change.
## Portrait stacks status, board, message and controls. Landscape (wider than tall)
## puts the board beside the controls. The header holds the stage and a Menu
## button; How to play and the Menu open as overlays on the same screen.

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const RidgeBoard = preload("res://scripts/ridge_board.gd")
const Milestones = preload("res://scripts/milestones.gd")

const TAP_REACH: float = 0.3
const BOARD_MIN: float = 150.0
const SIDE_MIN_WIDTH: float = 300.0
const PAIR_BUTTON_MIN: float = 120.0
const ABSORB_TEXT: String = "Absorbed."
const DODGE_TEXT: String = "Bracing."
const CLEARED_TEXT: String = "Cleared."
const LOST_TEXT: String = "Steadiness ran out."
const PAUSED_TEXT: String = "Press Start first."
const OVERLAY_DIM_ALPHA: float = 0.96
const CARD_INSET: float = 0.05
const PANEL_MAX: float = 0.9
const CARD_SEPARATION: int = 10
const SCROLL_ALLOWANCE: float = 16.0
const CAPTURE_STEPS: int = 100000
const CAPTURE_STEP: float = 0.25
const HEADER_SEPARATION: int = 10
const WIDE_MARGIN: int = 8

var stage_index: int = 1
var pace: String = Progress.PACE_NORMAL
var state: Dictionary = {}
var running: bool = false
var recorded: bool = false

var _header: HBoxContainer
var _title: Label
var _menu: Button
var _stack: VBoxContainer
var _row: HBoxContainer
var _side: VBoxContainer
var _status: Label
var _hint: Label
var _message: Label
var _board: RidgeBoard
var _controls: VBoxContainer
var _absorb: Button
var _dodge: Button
var _clear: Button
var _start: Button
var _next: Button
var _overlay: Control
var _card: PanelContainer
var _how_scroll: ScrollContainer
var _got_it: Button
var _how_panel: VBoxContainer
var _menu_panel: VBoxContainer
var _menu_list: VBoxContainer
var _wide: bool = false


func build() -> void:
	_header = HBoxContainer.new()
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_theme_constant_override("separation", HEADER_SEPARATION)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override("font_color", Palette.INK)
	_menu = make_button("Menu", _show_menu, "Open the menu: restart, choose a stage, how to play, settings")
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header.add_child(_title)
	_header.add_child(_menu)
	column.add_child(_header)

	_stack = VBoxContainer.new()
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.add_theme_constant_override("separation", 8)
	column.add_child(_stack)
	_row = HBoxContainer.new()
	_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row.add_theme_constant_override("separation", 16)
	_row.visible = false
	column.add_child(_row)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_SHRINK_END
	_side.add_theme_constant_override("separation", 8)
	_row.add_child(_side)

	_status = _line("")
	_hint = _line("")
	_hint.theme_type_variation = "SmallLabel"
	_message = _line("")
	_message.theme_type_variation = "SmallLabel"
	_board = RidgeBoard.new()
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.accessibility_name = "Ridge board. Tap a Second Arrow to clear it."
	_board.tapped.connect(_on_board_tapped)

	_controls = VBoxContainer.new()
	_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.add_theme_constant_override("separation", 8)
	_absorb = make_button("ABSORB", _on_absorb, "Absorb the incoming First Arrow")
	_absorb.add_to_group("primary")
	_dodge = make_button("DODGE", _on_dodge, "Dodge: brace for the incoming First Arrow")
	_dodge.add_to_group("primary")
	_clear = make_button("DISSOLVE NEAREST", _on_dissolve_nearest, "Dissolve the Second Arrow nearest the centre")
	_clear.add_to_group("primary")
	_start = make_button("Start", _on_start, "Start or pause the run")
	_start.add_to_group("primary")
	_next = make_button("Next stage", func() -> void: app.open_stage(stage_index + 1),
		"Open the next stage")
	var pair := HFlowContainer.new()
	pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_theme_constant_override("h_separation", 8)
	pair.add_theme_constant_override("v_separation", 8)
	for pair_button in [_absorb, _dodge]:
		pair_button.autowrap_mode = TextServer.AUTOWRAP_OFF
		pair.add_child(pair_button)
	_controls.add_child(pair)
	_controls.add_child(_clear)
	_controls.add_child(_start)
	_controls.add_child(_next)

	_place_portrait()
	_build_overlays()
	resized.connect(_on_resized)


func _line(text: String) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


func show_page() -> void:
	_relayout()
	_refresh()


func on_text_scale(scale_value: float) -> void:
	super.on_text_scale(scale_value)
	_board.font_px = roundi(Palette.BODY_PX * scale_value)
	_board.queue_redraw()
	_side.custom_minimum_size.x = SIDE_MIN_WIDTH * scale_value
	for pair_button in [_absorb, _dodge]:
		pair_button.custom_minimum_size.x = PAIR_BUTTON_MIN * scale_value
	_relayout()


## Loads the saved run for this stage and pace, or starts a new one.
func start(index: int, chosen_pace: String) -> void:
	stage_index = Stages.clamp_index(index)
	pace = chosen_pace
	_hide_overlay()
	var resume: Variant = app.progress.get("resume")
	if resume != null and int(resume["stage"]) == stage_index and resume["pace"] == pace:
		state = resume["run"]
		recorded = false
		running = false
		_show("Saved run ready.")
	else:
		_new_run()
		_show("Press Start when ready.")
	_refresh()


## Stops the clock and saves the run. Called when leaving or losing focus.
func pause_and_store() -> void:
	if state.is_empty():
		return
	running = false
	_store()
	_refresh()


func _process(delta: float) -> void:
	if not running or not Rules.is_playing(state):
		return
	state = Rules.step(state, delta)["state"]
	_refresh()


func _new_run() -> void:
	var stage: Dictionary = Stages.stage(stage_index)
	state = Rules.new_run_with(int(stage["seed"]), pace, stage["config"])
	running = false
	recorded = false
	_store()


func _store() -> void:
	if state.is_empty():
		return
	if Rules.is_playing(state):
		app.store_run(pace, stage_index, state)
	else:
		app.store_run(pace, stage_index, {})


func _on_start() -> void:
	if not bool(app.progress["seen_intro"]) and Rules.is_playing(state) and not running:
		_show_overlay("how")
		return
	if Rules.is_over(state):
		_new_run()
		running = true
		_show("")
	else:
		running = not running
		if running:
			_show("")
	_store()
	_refresh()


func _on_absorb() -> void:
	_act(Rules.absorb(state), ABSORB_TEXT)


func _on_dodge() -> void:
	_act(Rules.dodge(state), DODGE_TEXT)


func _on_dissolve_nearest() -> void:
	var id: int = Rules.nearest_arrow_id(state)
	if id < 0:
		_show("No Second Arrows yet.")
		return
	_act(Rules.dissolve(state, id), CLEARED_TEXT)


func _on_board_tapped(point: Vector2) -> void:
	var best_id: int = -1
	var best_distance: float = TAP_REACH
	for arrow in state["arrows"]:
		var distance: float = _board.arrow_point(arrow).distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_id = int(arrow["id"])
	if best_id >= 0:
		_act(Rules.dissolve(state, best_id), CLEARED_TEXT)


func _act(result: Dictionary, success_text: String) -> void:
	if not running:
		_show(PAUSED_TEXT)
		_refresh()
		return
	if result["ok"]:
		state = result["state"]
		_show(success_text)
		_store()
	else:
		_show("Not now.")
	_refresh()


func _record() -> void:
	if recorded:
		return
	recorded = true
	var won: bool = Rules.is_won(state)
	app.finish_run(pace, stage_index, won)
	if won:
		var line: String = "Stage %d cleared. %s" % [stage_index, Copy.tier_line(Rules.win_tier(state))]
		var badge: String = Milestones.record(str(stage_index), Stages.STAGE_COUNT)
		if badge != "":
			line += "\n" + badge
		_show(line)
	else:
		_show(LOST_TEXT)


func _refresh() -> void:
	if _status == null or state.is_empty():
		return
	if Rules.is_over(state):
		running = false
		_record()
	_title.text = "Stage %d · Wave %d/%d" % [stage_index, int(state["landed"]), Rules.total_waves(state)]
	_status.text = "Steadiness %d/%d · %s" % [
		roundi(float(state["steadiness"])), int(Rules.STEADINESS_MAX), app.pace_name(),
	]
	var tier: int = Rules.hint_tier(Progress.losses_for(app.progress, pace, stage_index))
	_hint.text = Copy.hint_for_tier(tier)
	_hint.visible = _hint.text != ""
	_board.reduce_motion = bool(app.progress.get("reduce_motion", false))
	_board.high_contrast = bool(app.progress.get("high_contrast", false))
	_board.set_state(state)
	_board.accessibility_name = "Ridge board. %s. %d Second Arrows on the ridge. Steadiness %d of %d." % [
		_incoming_text(), (state["arrows"] as Array).size(),
		roundi(float(state["steadiness"])), int(Rules.STEADINESS_MAX),
	]
	_start.text = "Pause" if running else ("New run" if Rules.is_over(state) else "Start")
	_next.visible = Rules.is_won(state) and stage_index < Stages.STAGE_COUNT


func _incoming_text() -> String:
	if Rules.is_won(state):
		return "The ridge is clear"
	if Rules.is_lost(state):
		return "The run has ended"
	if state["incoming"]:
		return "First Arrow %s lands in %.1f s" % [
			Rules.first_label(int(state["incoming_label"])), Rules.seconds_until_landing(state),
		]
	return "The next First Arrow is on its way"


func _show(text: String) -> void:
	if _message != null:
		_message.text = text


## Builds the How to play card and the Menu card once; both share the overlay layer.
## The card is centred and at most 90% of the screen in each direction. Its text
## scrolls inside only when it does not fit (150% text); the dismiss button sits
## outside that scroll box so it is always on screen.
func _build_overlays() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	var dim := ColorRect.new()
	dim.color = Color(Palette.BACKGROUND, OVERLAY_DIM_ALPHA)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Palette.card_style())
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_overlay.add_child(_card)
	var card_col := VBoxContainer.new()
	card_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_col.add_theme_constant_override("separation", 10)
	_card.add_child(card_col)

	_how_panel = VBoxContainer.new()
	_how_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_how_panel.add_theme_constant_override("separation", 10)
	_how_scroll = ScrollContainer.new()
	_how_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_how_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_how_scroll.add_child(_overlay_text(Copy.HOW_TO_PLAY, ""))
	_how_panel.add_child(_how_scroll)
	_got_it = make_button("Got it, start the run", _on_got_it, "Got it. Start the run.", true)
	_got_it.add_to_group("primary")
	_how_panel.add_child(_got_it)
	card_col.add_child(_how_panel)

	_menu_panel = VBoxContainer.new()
	_menu_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_panel.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(_overlay_text("Menu", "TitleLabel"))
	var menu_scroll := ScrollContainer.new()
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu_list = VBoxContainer.new()
	_menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_list.add_theme_constant_override("separation", 10)
	_menu_list.add_child(make_button("Restart this stage", _on_restart_stage,
		"Start this stage again from the beginning"))
	_menu_list.add_child(make_button("Choose a stage", _on_choose_stage,
		"Open the stage list. The current run is saved."))
	_menu_list.add_child(make_button("How to play", func() -> void: _show_overlay("how"),
		"Read how to play again"))
	_menu_list.add_child(make_button("Settings", _on_settings,
		"Open settings. Pace, text size and reduce motion."))
	menu_scroll.add_child(_menu_list)
	_menu_panel.add_child(menu_scroll)
	_menu_panel.add_child(make_button("Back to the stage", _hide_overlay, "Close the menu"))
	card_col.add_child(_menu_panel)
	app.overlay_host().add_child(_overlay)
	# Wrapped minimum heights are only known after the first layout pass; re-fit then.
	for panel in [_how_panel, _menu_panel]:
		panel.minimum_size_changed.connect(_queue_fit)
	_how_panel.visible = false
	_menu_panel.visible = false


func _overlay_text(text: String, variation: String) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if variation != "":
		item.theme_type_variation = variation
	return item


func _show_overlay(which: String) -> void:
	running = false
	_store()
	_refresh()
	_overlay.visible = true
	_how_panel.visible = which == "how"
	_menu_panel.visible = which == "menu"
	_fit_card()


func _show_menu() -> void:
	_show_overlay("menu")


func _hide_overlay() -> void:
	if _overlay != null:
		_overlay.visible = false


## Sizes the visible card to its content, centred. The card is 90% of the screen
## wide; its height is the content height, capped at 90% of the screen. The how-to
## text keeps its own height so it scrolls only when the card is too short for it.
func _queue_fit() -> void:
	call_deferred("_fit_card")


func _fit_card() -> void:
	if _card == null or _overlay == null:
		return
	var screen: Vector2 = _overlay.size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var pad: Vector2 = _card.get_theme_stylebox("panel").get_minimum_size()
	var width: float = screen.x * (1.0 - 2.0 * CARD_INSET)
	var body: float = _how_body_height(width - pad.x) if _how_panel.visible else _menu_body_height()
	var height: float = minf(body + pad.y, screen.y * PANEL_MAX)
	_card.offset_left = -width * 0.5
	_card.offset_right = width * 0.5
	_card.offset_top = -height * 0.5
	_card.offset_bottom = height * 0.5


## Height of the how-to text (at its wrapped height for the card width) plus the
## dismiss button. The text label's minimum height is set to that same value.
func _how_body_height(inner_width: float) -> float:
	var text: Label = _how_scroll.get_child(0)
	var font: Font = text.get_theme_font("font")
	var font_px: int = text.get_theme_font_size("font_size")
	var wrap_width: float = maxf(inner_width - SCROLL_ALLOWANCE, 1.0)
	var lines_h: float = font.get_multiline_string_size(
		text.text, HORIZONTAL_ALIGNMENT_LEFT, wrap_width, font_px).y
	var line_count: float = roundf(lines_h / font.get_height(font_px))
	var gaps: float = maxf(line_count - 1.0, 0.0) * float(text.get_theme_constant("line_spacing"))
	var text_h: float = ceilf(lines_h + gaps)
	text.custom_minimum_size.y = text_h
	return text_h + CARD_SEPARATION + _got_it.get_combined_minimum_size().y


## Height of the Menu title, the list of actions and the Back button.
func _menu_body_height() -> float:
	var title: Control = _menu_panel.get_child(0)
	var back: Control = _menu_panel.get_child(_menu_panel.get_child_count() - 1)
	return title.get_combined_minimum_size().y + CARD_SEPARATION \
		+ _menu_list.get_combined_minimum_size().y + CARD_SEPARATION \
		+ back.get_combined_minimum_size().y


## Capture helper: dismisses overlays and plays the rules, absorbing each First
## Arrow, until a First Arrow is counting down and at least two Second Arrows are
## on the ridge. The clock is left paused so the frame is stable.
func capture_advance() -> void:
	start(1, app.current_pace())
	var clock: float = 0.0
	var guard: int = 0
	while guard < CAPTURE_STEPS and Rules.is_playing(state):
		guard += 1
		if state["incoming"] and state["stance"] == Rules.STANCE_NONE:
			state = Rules.absorb(state)["state"]
		state = Rules.step(state, CAPTURE_STEP)["state"]
		clock += CAPTURE_STEP
		if state["incoming"] and (state["arrows"] as Array).size() >= 2:
			break
	running = false
	_show("Paused. Press Start to continue.")
	_store()
	_refresh()


func _on_got_it() -> void:
	app.mark_intro_seen()
	_hide_overlay()
	if Rules.is_playing(state):
		running = true
		_show("")
	_store()
	_refresh()


func _on_restart_stage() -> void:
	_hide_overlay()
	_new_run()
	_show("Restarted. Press Start when ready.")
	_refresh()


func _on_choose_stage() -> void:
	_hide_overlay()
	app.open("stages")


func _on_settings() -> void:
	_hide_overlay()
	app.open("settings")


func _place(node: Node, parent: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	parent.add_child(node)


func _place_portrait() -> void:
	for node in [_status, _hint, _board, _message, _controls]:
		_place(node, _stack)


func _on_resized() -> void:
	call_deferred("_relayout")


## Switches between the stacked and side-by-side arrangements on the page shape.
func _relayout() -> void:
	if _board == null:
		return
	var wide: bool = size.x > size.y
	if wide != _wide:
		_wide = wide
		if wide:
			_place(_header, _side)
			_side.move_child(_header, 0)
			_place(_board, _row)
			_row.move_child(_board, 0)
			_place(_side, _row)
			for node in [_status, _hint, _message, _controls]:
				_place(node, _side)
			_row.visible = true
			_stack.visible = false
			set_margin(WIDE_MARGIN)
		else:
			_place(_header, column)
			column.move_child(_header, 0)
			_place_portrait()
			_row.visible = false
			_stack.visible = true
			set_margin(MARGIN)
	_board.custom_minimum_size = Vector2(0.0, BOARD_MIN)
	_fit_card()
