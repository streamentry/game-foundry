extends Control
## Builds the tea-stall screen in code and drives the pure rules in guest_rules.gd.
## Portrait: header, board, conversation, replies. Landscape: board and conversation on the left,
## replies on the right. Everything sits in one page scroll that only scrolls when text is enlarged.

const Rules = preload("res://scripts/guest_rules.gd")
const Data = preload("res://scripts/guests.gd")
const Progress = preload("res://scripts/progress.gd")
const StallBoard = preload("res://scripts/stall_board.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const PAGE_MARGIN: int = 6
const BOARD_HEIGHT: float = 80.0
const CONVO_MIN: float = 48.0
const ACTION_HEIGHT: float = 52.0
const REPLY_MIN: float = 56.0
const REPLY_PAD: float = 14.0
const OPTION_SLOTS: int = 4
const INTRO_MAX_WIDTH: float = 520.0
const OUTCOME_CUES: Dictionary = {"revealed": "Opened up", "stormed": "Walked out", "left": "Left"}

var data: Dictionary = {}
var state: Dictionary = {}
var text_scale: float = 1.0
var options_now: Array = []
var landscape: bool = false
var laid_out: bool = false
var holder: Control

var content: Control
var margin: MarginContainer
var page_scroll: ScrollContainer
var portrait_box: VBoxContainer
var landscape_box: HBoxContainer
var left_col: VBoxContainer
var right_col: VBoxContainer
var header_row: BoxContainer
var actions_row: HBoxContainer
var status_label: Label
var tea_button: Button
var menu_button: Button
var board: Control
var convo_scroll: ScrollContainer
var convo_column: VBoxContainer
var speaker_label: Label
var echo_label: Label
var line_label: Label
var note_label: Label
var hint_label: Label
var reply_box: VBoxContainer
var reply_buttons: Array = []
var next_button: Button

var intro: Control
var intro_panel: PanelContainer
var intro_body_scroll: ScrollContainer
var intro_body: Label
var intro_button: Button

var menu: Control
var menu_column: VBoxContainer
var menu_night_buttons: Array = []
var menu_continue_button: Button
var menu_pace_button: Button
var menu_text_button: Button
var menu_motion_button: Button
var menu_ledger: Label


func _ready() -> void:
	data = Progress.load_saved()
	_build_ui()
	apply_text_scale(float(data["text_percent"]) / 100.0)
	## The intro body's height cap depends on the real size, so re-lay out whenever the size settles.
	resized.connect(_relayout)
	_load_run()
	intro.visible = not bool(data["seen_intro"])
	menu.visible = false
	board.call("set_motion", not bool(data["reduce_motion"]))
	_refresh()


func _process(delta: float) -> void:
	if state.is_empty() or Rules.is_night_over(state):
		return
	var before: float = float(state["typed"])
	state = Rules.step(state, delta, String(data["pace"]))
	if float(state["typed"]) != before:
		line_label.text = Rules.visible_text(state)


## Public: rescales every font, minimum height and layout. Accepts 1.0, 1.25 or 1.5.
func apply_text_scale(next_scale: float) -> void:
	text_scale = clampf(next_scale, 1.0, 1.5)
	theme = ThemeBuilder.build(text_scale)
	## Enlarged text stacks the status line above the buttons instead of squeezing it beside them.
	header_row.vertical = text_scale > 1.0
	tea_button.custom_minimum_size.y = ACTION_HEIGHT * text_scale
	menu_button.custom_minimum_size.y = ACTION_HEIGHT * text_scale
	next_button.custom_minimum_size.y = ACTION_HEIGHT * text_scale
	for button in reply_buttons:
		button.custom_minimum_size.y = REPLY_MIN * text_scale
		_fit_reply(button)
	for button in menu_night_buttons + [menu_continue_button, menu_pace_button, menu_text_button, menu_motion_button]:
		button.custom_minimum_size.y = ACTION_HEIGHT * text_scale
	intro_button.custom_minimum_size.y = ACTION_HEIGHT * text_scale
	_relayout()


## Public: dismisses any overlay and shows real play: night one, first guest, one listening reply.
## Does not write the save file, so screenshots never change player progress.
func capture_play_state() -> void:
	intro.visible = false
	menu.visible = false
	state = Rules.new_night(1)
	state = Rules.choose(state, _first_option_of_kind("listen"))["state"]
	state = Rules.skip_typing(state)
	_refresh()


## Public: dismisses the first-run overlay and remembers that it was seen.
func dismiss_intro() -> void:
	intro.visible = false
	data["seen_intro"] = true
	_save_settings()
	_sync_overlays()


func _first_option_of_kind(kind: String) -> String:
	for raw in Rules.options(state):
		if String(raw["kind"]) == kind:
			return String(raw["id"])
	return ""


func _load_run() -> void:
	if typeof(data["run"]) == TYPE_DICTIONARY:
		var back: Dictionary = Rules.resume(data["run"], data["revealed"], data["memory"], int(data["streak"]))
		if bool(back["ok"]):
			state = back["state"]
			return
	state = Rules.new_night(int(data["night"]), data["revealed"], data["memory"], int(data["streak"]))


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	SafeArea.attach(content)
	margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, PAGE_MARGIN)
	content.add_child(margin)
	holder = Control.new()
	holder.visible = false
	add_child(holder)
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(page_scroll)
	portrait_box = VBoxContainer.new()
	landscape_box = HBoxContainer.new()
	for box in [portrait_box, landscape_box]:
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 4)
	left_col = VBoxContainer.new()
	right_col = VBoxContainer.new()
	for col in [left_col, right_col]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
	left_col.size_flags_stretch_ratio = 0.8
	right_col.size_flags_stretch_ratio = 1.2
	_build_header()
	_build_board_and_conversation()
	_build_replies()
	_build_intro()
	_build_menu()


func _build_header() -> void:
	header_row = BoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	status_label = _label("", "Small")
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(status_label)
	actions_row = HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	tea_button = _button("Pour tea", true)
	tea_button.custom_minimum_size.x = 104.0
	tea_button.pressed.connect(_on_tea_pressed)
	actions_row.add_child(tea_button)
	menu_button = _button("Menu", true)
	menu_button.custom_minimum_size.x = 96.0
	menu_button.pressed.connect(_open_menu)
	actions_row.add_child(menu_button)
	header_row.add_child(actions_row)


func _build_board_and_conversation() -> void:
	board = StallBoard.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size = Vector2(0, BOARD_HEIGHT)
	board.accessibility_name = "Tea stall board"
	convo_scroll = ScrollContainer.new()
	convo_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	convo_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	convo_scroll.custom_minimum_size = Vector2(0, CONVO_MIN)
	convo_column = VBoxContainer.new()
	convo_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	convo_column.add_theme_constant_override("separation", 4)
	convo_scroll.add_child(convo_column)
	speaker_label = _label("", "Small")
	convo_column.add_child(speaker_label)
	echo_label = _label("", "Small")
	convo_column.add_child(echo_label)
	line_label = _label("", "Body")
	line_label.mouse_filter = Control.MOUSE_FILTER_STOP
	line_label.gui_input.connect(_on_line_input)
	convo_column.add_child(line_label)
	note_label = _label("", "Small")
	convo_column.add_child(note_label)
	hint_label = _label("", "Small")
	hint_label.add_theme_stylebox_override("normal", _hint_box())
	convo_column.add_child(hint_label)


func _build_replies() -> void:
	reply_box = VBoxContainer.new()
	reply_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reply_box.add_theme_constant_override("separation", 6)
	for slot in range(OPTION_SLOTS):
		var button := _button("", true)
		button.custom_minimum_size.y = REPLY_MIN
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caption := _label("", "Reply")
		caption.set_anchors_preset(Control.PRESET_FULL_RECT)
		caption.offset_left = 14.0
		caption.offset_right = -14.0
		caption.offset_top = 6.0
		caption.offset_bottom = -6.0
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(caption)
		button.set_meta("caption", caption)
		button.pressed.connect(_on_reply_pressed.bind(slot))
		button.resized.connect(_fit_reply.bind(button))
		reply_box.add_child(button)
		reply_buttons.append(button)
	next_button = _button("Next guest", true)
	next_button.visible = false
	next_button.pressed.connect(_on_next_pressed)
	reply_box.add_child(next_button)


func _build_intro() -> void:
	intro = Control.new()
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(Palette.PAPER, 0.94)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.add_child(center)
	intro_panel = PanelContainer.new()
	intro_panel.add_theme_stylebox_override("panel", _panel_box())
	center.add_child(intro_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	intro_panel.add_child(column)
	column.add_child(_label(Copy.TITLE, "Title"))
	intro_body_scroll = ScrollContainer.new()
	intro_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(intro_body_scroll)
	intro_body = _label(Copy.HOW_TO_PLAY, "Menu")
	intro_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_body_scroll.add_child(intro_body)
	intro_button = _button("Start", true)
	intro_button.pressed.connect(dismiss_intro)
	column.add_child(intro_button)
	add_child(intro)


func _build_menu() -> void:
	menu = PanelContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_theme_stylebox_override("panel", _panel_box())
	var pad := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	menu.add_child(pad)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pad.add_child(scroll)
	menu_column = VBoxContainer.new()
	menu_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_column.add_theme_constant_override("separation", 8)
	scroll.add_child(menu_column)
	menu_column.add_child(_label("Menu", "Title"))
	var close_button := _button("Close menu", true)
	close_button.pressed.connect(_close_menu)
	menu_column.add_child(close_button)
	menu_continue_button = _button("Continue", true)
	menu_continue_button.pressed.connect(_close_menu)
	menu_column.add_child(menu_continue_button)
	menu_column.add_child(_label("Nights", "Menu"))
	for night in range(1, Data.night_count() + 1):
		var night_button := _button("", true)
		night_button.pressed.connect(_choose_night.bind(night))
		menu_column.add_child(night_button)
		menu_night_buttons.append(night_button)
	menu_pace_button = _button("", true)
	menu_pace_button.pressed.connect(_on_pace_pressed)
	menu_column.add_child(menu_pace_button)
	menu_text_button = _button("", true)
	menu_text_button.pressed.connect(_on_text_size_pressed)
	menu_column.add_child(menu_text_button)
	menu_motion_button = _button("", true)
	menu_motion_button.pressed.connect(_on_motion_pressed)
	menu_column.add_child(menu_motion_button)
	Telemetry.switch_after(menu_motion_button)
	var how_button := _button("How to play", true)
	how_button.pressed.connect(_show_how_to_play)
	menu_column.add_child(how_button)
	menu_column.add_child(_label("Ledger of the night", "Menu"))
	menu_ledger = _label("", "Menu")
	menu_column.add_child(menu_ledger)
	add_child(menu)


func _label(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = StringName(variation + "Label")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, ACTION_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = text
	if primary:
		button.add_to_group("primary")
	return button


func _panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.PANEL
	box.border_color = Palette.INK
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.shadow_color = Palette.SHADOW
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	return box


func _hint_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.HINT_FILL
	box.border_color = Palette.INK
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


## Portrait stacks everything; landscape puts the board and conversation beside the replies.
func _relayout() -> void:
	if not is_inside_tree():
		return
	var wide: bool = size.x > size.y
	if wide != landscape or not laid_out:
		laid_out = true
		landscape = wide
		for node in [status_label, actions_row, header_row, board, convo_scroll, reply_box, left_col, right_col, portrait_box, landscape_box]:
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
		if landscape:
			page_scroll.add_child(landscape_box)
			landscape_box.add_child(left_col)
			landscape_box.add_child(right_col)
			left_col.add_child(status_label)
			left_col.add_child(board)
			left_col.add_child(convo_scroll)
			left_col.add_child(actions_row)
			right_col.add_child(reply_box)
			holder.add_child(portrait_box)
			holder.add_child(header_row)
		else:
			page_scroll.add_child(portrait_box)
			header_row.add_child(status_label)
			header_row.add_child(actions_row)
			portrait_box.add_child(header_row)
			portrait_box.add_child(board)
			portrait_box.add_child(convo_scroll)
			portrait_box.add_child(reply_box)
			holder.add_child(landscape_box)
			holder.add_child(left_col)
			holder.add_child(right_col)
	board.custom_minimum_size.y = BOARD_HEIGHT * text_scale
	intro_panel.custom_minimum_size.x = minf(size.x * 0.9, INTRO_MAX_WIDTH)
	var room: float = size.y * 0.9 - 170.0 * text_scale
	## A wrapped label reports one line before layout, so measure the wrapped text with the font.
	var text_width: float = intro_panel.custom_minimum_size.x - 56.0
	var font: Font = intro_body.get_theme_font("font")
	var font_size: int = intro_body.get_theme_font_size("font_size")
	var text_height: float = font.get_multiline_string_size(intro_body.text, HORIZONTAL_ALIGNMENT_LEFT, text_width, font_size).y
	var line_count: float = roundf(text_height / font.get_height(font_size))
	var spacing: float = float(intro_body.get_theme_constant("line_spacing"))
	intro_body_scroll.custom_minimum_size.y = maxf(0.0, minf(text_height + line_count * spacing + 8.0, room))


func _fit_reply(button: Button) -> void:
	if not button.has_meta("caption"):
		return
	var caption: Label = button.get_meta("caption")
	var width: float = button.size.x - 28.0
	if width < 60.0:
		width = maxf(size.x - 120.0, 200.0)
	var font: Font = caption.get_theme_font("font")
	var font_size: int = caption.get_theme_font_size("font_size")
	var text_size: Vector2 = font.get_multiline_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size)
	var want: float = maxf(REPLY_MIN * text_scale, text_size.y + REPLY_PAD * text_scale)
	if absf(button.custom_minimum_size.y - want) > 0.5:
		button.custom_minimum_size.y = want


func _refresh() -> void:
	if state.is_empty():
		return
	if bool(data["reduce_motion"]) and not Rules.is_night_over(state):
		state = Rules.skip_typing(state)
	var over: bool = Rules.is_night_over(state)
	var done: bool = String(state["phase"]) == "done"
	options_now = Rules.options(state)
	status_label.text = _status_text(over)
	speaker_label.text = _speaker_text(over)
	echo_label.text = Rules.echo_text(state)
	echo_label.visible = not echo_label.text.is_empty()
	board.call("set_view", _board_view())
	board.accessibility_name = _board_name(over)
	line_label.text = _line_text(over)
	note_label.text = String(state["note"])
	note_label.visible = not String(state["note"]).is_empty()
	hint_label.text = Rules.hint(state)
	hint_label.visible = not hint_label.text.is_empty()
	for slot in range(OPTION_SLOTS):
		_set_reply(slot, over)
	tea_button.disabled = over or done
	next_button.visible = over or done
	next_button.text = _next_text(over)
	next_button.accessibility_name = next_button.text
	_fit_all_replies()
	_sync_overlays()


func _line_text(over: bool) -> String:
	if over:
		return "The night is over. The kettle is cold and the lantern is low. " + Rules.tally_sentence(Rules.night_tally(state))
	return Rules.visible_text(state)


func _status_text(over: bool) -> String:
	var night: int = int(state["night"])
	if over:
		return "Night %d complete" % night
	var total: int = Data.NIGHTS[night - 1].size()
	return "Night %d · Guest %d of %d" % [night, int(state["index"]) + 1, total]


func _speaker_text(over: bool) -> String:
	if over:
		return ""
	var guest: Dictionary = Data.GUESTS[Rules.current_guest(state)]
	return "%s, %s" % [guest["name"], guest["role"]]


func _board_view() -> Dictionary:
	var guest_id: String = Rules.current_guest(state)
	var threshold: int = 0
	if not guest_id.is_empty():
		threshold = int(Data.GUESTS[guest_id]["threshold"])
	return {
		"openness": int(state["openness"]),
		"threshold": threshold,
		"calm": int(state["calm"]),
		"over": Rules.is_night_over(state),
		"outcome": String(state["outcome"]),
		"tally": Rules.night_tally(state)["outcomes"] if Rules.is_night_over(state) else [],
	}


func _board_name(over: bool) -> String:
	if over:
		return "Tea stall board. The night is over. " + Rules.tally_sentence(Rules.night_tally(state))
	var view: Dictionary = _board_view()
	return "Tea stall board. Guest openness %d. Cup of tea %s." % [
		int(view["openness"]), "poured" if int(view["calm"]) > 0 else "not poured"]


func _next_text(over: bool) -> String:
	if not over:
		return "Next guest"
	if int(state["night"]) >= Data.night_count():
		return "Back to the menu"
	return "Start night %d" % (int(state["night"]) + 1)


func _set_reply(slot: int, over: bool) -> void:
	var button: Button = reply_buttons[slot]
	var shown: bool = not over and slot < options_now.size()
	button.visible = shown
	if not shown:
		return
	var option: Dictionary = options_now[slot]
	var caption: Label = button.get_meta("caption")
	caption.text = String(option["text"])
	button.accessibility_name = caption.text
	_fit_reply(button)


func _fit_all_replies() -> void:
	for button in reply_buttons:
		_fit_reply(button)


func _after_change() -> void:
	_persist(true)
	_refresh()


## Writes progress after every change, so a visit can resume mid-conversation after a restart.
func _persist(save: bool) -> void:
	if state.is_empty() or not save:
		return
	data["revealed"] = state["revealed"]
	data["memory"] = state["memory"]
	data["streak"] = state["streak"]
	data["night"] = state["night"]
	if Rules.is_night_over(state):
		data["nights_done"] = maxi(int(data["nights_done"]), int(state["night"]))
		data["run"] = null
	else:
		data["run"] = Rules.snapshot(state)
	Progress.save(data)


func _save_settings() -> void:
	Progress.save(data)


func _on_reply_pressed(slot: int) -> void:
	if slot >= options_now.size():
		return
	var result: Dictionary = Rules.choose(state, String(options_now[slot]["id"]))
	if not bool(result["ok"]):
		return
	state = result["state"]
	_after_change()


func _on_tea_pressed() -> void:
	var result: Dictionary = Rules.pour_tea(state)
	if bool(result["ok"]):
		state = result["state"]
		_after_change()


func _on_next_pressed() -> void:
	if Rules.is_night_over(state):
		if int(state["night"]) >= Data.night_count():
			_open_menu()
		else:
			_start_night(int(state["night"]) + 1)
		return
	var result: Dictionary = Rules.next_guest(state)
	if not bool(result["ok"]):
		return
	state = result["state"]
	_after_change()


func _start_night(night: int) -> void:
	data["night"] = night
	data["run"] = null
	state = Rules.new_night(night, data["revealed"], data["memory"], int(data["streak"]))
	_persist(true)
	_refresh()


func _choose_night(night: int) -> void:
	if night > int(data["nights_done"]) + 1:
		return
	_start_night(night)
	_close_menu()


func _open_menu() -> void:
	intro.visible = false
	menu.visible = true
	_update_menu()
	_sync_overlays()


func _close_menu() -> void:
	menu.visible = false
	_refresh()


func _show_how_to_play() -> void:
	menu.visible = false
	intro.visible = true
	_sync_overlays()


## While an overlay covers the page, its buttons are hidden so they cannot be reached or overlap it.
func _sync_overlays() -> void:
	var covered: bool = intro.visible or menu.visible
	actions_row.visible = not covered
	reply_box.visible = not covered


func _update_menu() -> void:
	var done: int = int(data["nights_done"])
	for index in range(menu_night_buttons.size()):
		var night: int = index + 1
		var button: Button = menu_night_buttons[index]
		var label: String = "Night %d: %s" % [night, Data.NIGHT_TITLES[index]]
		if night <= done:
			label += " (finished)"
		button.text = label
		button.accessibility_name = label
		button.disabled = night > done + 1
	var resume_label: String = "Continue night %d" % int(state.get("night", 1)) if not Rules.is_night_over(state) else "Continue"
	menu_continue_button.text = resume_label
	menu_pace_button.text = "Typing pace: " + ("Slow" if String(data["pace"]) == "slow" else "Normal")
	menu_text_button.text = "Text size: %d%%" % int(data["text_percent"])
	menu_motion_button.text = "Reduce motion: " + ("on" if bool(data["reduce_motion"]) else "off")
	menu_ledger.text = _ledger_text()


func _ledger_text() -> String:
	var lines: Array = ["Night %d" % int(state.get("night", 1))]
	for entry in state.get("ledger", []):
		var guest: Dictionary = Data.GUESTS[String(entry["guest"])]
		lines.append("%s (%s): %s" % [guest["name"], OUTCOME_CUES[String(entry["outcome"])], entry["line"]])
	if lines.size() == 1:
		lines.append("Nobody has settled yet.")
	lines.append("")
	lines.append("Regulars remember:")
	var remembered: Array = []
	for guest_id in ["corin", "harlan", "bea", "felix", "rosa", "iris"]:
		var memory: Dictionary = data["memory"]
		if memory.has(guest_id):
			remembered.append("%s: %s last time" % [Data.GUESTS[guest_id]["name"], OUTCOME_CUES[String(memory[guest_id])]])
	lines.append("\n".join(PackedStringArray(remembered)) if not remembered.is_empty() else "No one yet.")
	return "\n".join(PackedStringArray(lines))


func _on_pace_pressed() -> void:
	data["pace"] = "normal" if String(data["pace"]) == "slow" else "slow"
	_save_settings()
	_update_menu()


func _on_text_size_pressed() -> void:
	var order: Array = Progress.TEXT_PERCENTS
	var at: int = order.find(int(data["text_percent"]))
	data["text_percent"] = int(order[(at + 1) % order.size()])
	apply_text_scale(float(data["text_percent"]) / 100.0)
	_save_settings()
	_update_menu()


func _on_motion_pressed() -> void:
	data["reduce_motion"] = not bool(data["reduce_motion"])
	board.call("set_motion", not bool(data["reduce_motion"]))
	_save_settings()
	_update_menu()
	_refresh()


func _on_line_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventScreenTouch):
		return
	if event.get("pressed") != true:
		return
	if state.is_empty() or Rules.is_night_over(state):
		return
	state = Rules.skip_typing(state)
	line_label.text = Rules.visible_text(state)
