extends Control
# The one Region Digits screen: the board, a digit pad with Clear, and Undo, Hint, Restart and Next. A "?"
# button opens a help sheet with the rules, a key to the marks and the reason for the last hint. No timer,
# no ads, no account. Progress is saved after every change.

const BoardLibrary := preload("res://scripts/play/board_library.gd")
const PlayState := preload("res://scripts/play/play_state.gd")
const ProgressStore := preload("res://scripts/play/progress_store.gd")
const BoardView := preload("res://scripts/ui/board_view.gd")
const Telemetry := preload("res://scripts/telemetry/telemetry.gd")
const ReviewBridge := preload("res://scripts/foundry/review_bridge.gd")

const TITLE := "Region Digits"
const BOARD_LABEL := "Board %d of %d"
const MARGIN := 16
const GAP := 10
const PAD_GAP := 6
const TEXT_SIZE := 18
const TITLE_SIZE := 22
const TOUCH_MIN := 48
const INK := Color("1d2630")
const INK_DIM := Color("4d5863")
const BUTTON_FILL := Color("e6dcc6")
const BUTTON_PRESSED := Color("d6c9ab")
const SHEET_FILL := Color("f4efe4")
const FOCUS_INK := Color("2d6a8f")

# The review gate's release number: one per public version and never lower. Version 1.0.0, build 1.
const REVIEW_RELEASE := 1

const PROMPT_START := "Tap a square, then a digit."
const PROMPT_CLASH := "That digit repeats in its region or touches an equal digit."
const PROMPT_SOLVED := "Board complete. Press Next for another."
const PROMPT_NO_BOARDS := "No boards are available."
const PROMPT_NOTHING_TO_UNDO := "Nothing to undo yet."
const PROMPT_ALREADY_START := "The board is already at the start."
const PROMPT_RESTARTED := "Your digits are cleared. Undo brings them back."
const WHY_EMPTY := "Press Hint first. The reason for the last hint shows here."

const STEPS := [
	"1. Each region holds the digits 1 to its size, once each.",
	"2. Equal digits never touch, not even on a diagonal.",
	"3. Fill every empty square. The board is done when every rule holds.",
]
const KEY := [
	"Dot: a digit from the puzzle. It cannot be changed.",
	"Underline: this digit breaks a rule.",
	"Blue outline: the square the last hint is about.",
]

var _boards: Array = []
var _index := 0
var _state: PlayState = null
var _progress: Dictionary = {}
var _hint_cell := -1
# The review gate keeps its own counts, apart from the save. Tests point this at a scratch file.
var review_storage_path := "user://foundry_review_gate.json"
var _review = null

var _board_label: Label
var _status: Label
var _board_view: BoardView
var _digit_buttons: Array = []
var _clear_button: Button
var _undo_button: Button
var _hint_button: Button
var _restart_button: Button
var _next_button: Button
var _help_button: Button
var _help_sheet: PanelContainer
var _help_close: Button
var _why_label: Label
var _settings_button: Button
var _settings_sheet: PanelContainer
var _settings_close: Button


func _ready() -> void:
	_build_ui()
	_boards = BoardLibrary.load_boards()
	_progress = ProgressStore.load_progress()
	_review = ReviewBridge.new(review_storage_path)
	_review.load_state()
	if _boards.is_empty():
		_status.text = PROMPT_NO_BOARDS
		_set_play_enabled(false)
		return
	open_board(clampi(int(_progress["current"]), 0, _boards.size() - 1))


# Public entry points. The buttons and the board call these, and so do the tests.

func open_board(i: int) -> void:
	_index = i
	var board: Dictionary = _boards[i]
	_state = PlayState.new(board)
	var saved = _progress["boards"].get(str(board["id"]), {})
	if typeof(saved) == TYPE_DICTIONARY and saved.has("values"):
		_state.restore(saved["values"])
	_hint_cell = -1
	_progress["current"] = i
	_save()
	_refresh()
	_status.text = PROMPT_SOLVED if _state.is_solved() else PROMPT_START


func tap_cell(i: int) -> void:
	if _state == null:
		return
	_hint_cell = -1
	_state.select(i)
	_refresh()


func press_digit(d: int) -> void:
	if _state == null:
		return
	var r := _state.enter_digit(d)
	if not r["ok"]:
		_status.text = _message_for(str(r["reason"]))
		return
	_after_change()


func press_clear() -> void:
	if _state == null:
		return
	var r := _state.clear_selected()
	if not r["ok"]:
		_status.text = _message_for(str(r["reason"]))
		return
	_after_change()


func press_undo() -> void:
	if _state == null:
		return
	if not _state.undo():
		_status.text = PROMPT_NOTHING_TO_UNDO
		return
	_hint_cell = -1
	_after_change(PROMPT_START)


func press_restart() -> void:
	if _state == null:
		return
	if not _state.restart():
		_status.text = PROMPT_ALREADY_START
		return
	_hint_cell = -1
	_after_change(PROMPT_RESTARTED)


func press_hint() -> void:
	if _state == null:
		return
	var h := _state.hint()
	if not h["ok"]:
		_status.text = _message_for(str(h["reason"]))
		return
	_hint_cell = int(h["cell"])
	_status.text = "Hint: put %d in the outlined square." % int(h["digit"])
	_refresh()


func press_next() -> void:
	if _boards.is_empty():
		return
	open_board((_index + 1) % _boards.size())


func open_help() -> void:
	var why := WHY_EMPTY
	if _state != null and not _state.last_hint.is_empty():
		why = str(_state.last_hint["why"])
	_why_label.text = why
	_help_sheet.visible = true
	_help_close.grab_focus()


func close_help() -> void:
	_help_sheet.visible = false
	_help_button.grab_focus()


func open_settings() -> void:
	_settings_sheet.visible = true
	_settings_close.grab_focus()


func close_settings() -> void:
	_settings_sheet.visible = false
	_settings_button.grab_focus()


func settings_open() -> bool:
	return _settings_sheet.visible


func status_text() -> String:
	return _status.text


func help_open() -> bool:
	return _help_sheet.visible


func play_state() -> PlayState:
	return _state


func board_index() -> int:
	return _index


# Internal helpers.

func _after_change(prompt: String = "") -> void:
	_hint_cell = -1
	var newly_solved := _state.is_solved() and not _saved_as_solved()
	_save()
	_refresh()
	if _state.is_solved():
		_status.text = PROMPT_SOLVED
	elif prompt != "":
		_status.text = prompt
	elif _state.selected >= 0 and _state.bad_cells().has(_state.selected):
		_status.text = PROMPT_CLASH
	else:
		_status.text = PROMPT_START
	if newly_solved:
		_round_completed()


func _refresh() -> void:
	if _state == null:
		return
	_board_label.text = BOARD_LABEL % [_index + 1, _boards.size()]
	_board_view.show_board(_state.puzzle, _state.values, _state.selected, _hint_cell, _state.bad_cells())
	_undo_button.disabled = not _state.can_undo()
	_restart_button.disabled = _state.values == _state.givens_copy()
	_hint_button.disabled = _state.is_solved()


func _save() -> void:
	if _state == null:
		return
	var id := str(_boards[_index]["id"])
	_progress["boards"][id] = {"values": _state.to_saved(), "solved": _state.is_solved()}
	ProgressStore.save_progress(_progress)


# A round counts when its board turns solved from a save that was not solved. The review gate records
# each counted round, then asks at this natural pause, and only once it has seen rounds on three local
# days. A pause with the help or settings sheet open uses the attempt up without asking.
func _saved_as_solved() -> bool:
	var entry = _progress["boards"].get(str(_boards[_index]["id"]), {})
	return typeof(entry) == TYPE_DICTIONARY and bool(entry.get("solved", false))


func _round_completed() -> void:
	if _review == null or not _review.record_completion(_review.completions() + 1):
		return
	_review.maybe_request_review(REVIEW_RELEASE, not (help_open() or settings_open()))


func _message_for(reason: String) -> String:
	match reason:
		"no_selection":
			return "Tap a square first."
		"given":
			return "That digit comes from the puzzle."
		"out_of_range":
			return "Digits run from 1 to 5."
		"already_blank":
			return "That square is already empty."
		"fix_marks_first":
			return "Fix the underlined digits first."
		"board_full":
			return "Every square is filled."
	return PROMPT_START


# Keeps the header and the controls clear of a notch, a status bar or a home indicator. The safe area is
# read in screen units and converted to this screen's logical units. Where the platform reports no safe
# area (desktop, headless), the margins stay as they are.
func _apply_safe_area(margin: MarginContainer) -> void:
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0.0 or screen.y <= 0.0 or safe.size == Vector2i.ZERO:
		return
	var k := get_viewport_rect().size / screen
	var left := ceili(maxf(float(safe.position.x), 0.0) * k.x)
	var top := ceili(maxf(float(safe.position.y), 0.0) * k.y)
	var right := ceili(maxf(screen.x - float(safe.end.x), 0.0) * k.x)
	var bottom := ceili(maxf(screen.y - float(safe.end.y), 0.0) * k.y)
	margin.add_theme_constant_override("margin_left", MARGIN + left)
	margin.add_theme_constant_override("margin_top", MARGIN + top)
	margin.add_theme_constant_override("margin_right", MARGIN + right)
	margin.add_theme_constant_override("margin_bottom", MARGIN + bottom)


func _set_play_enabled(on: bool) -> void:
	for b in _digit_buttons:
		b.disabled = not on
	_clear_button.disabled = not on
	_undo_button.disabled = not on
	_hint_button.disabled = not on
	_restart_button.disabled = not on
	_next_button.disabled = not on


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = BoardView.PAPER
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	_apply_safe_area(margin)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	margin.add_child(column)

	column.add_child(_build_header())
	_board_label = _label("", TEXT_SIZE)
	_board_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_board_label)

	_board_view = BoardView.new()
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.cell_tapped.connect(tap_cell)
	column.add_child(_board_view)

	_status = _label(PROMPT_START, TEXT_SIZE)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, TEXT_SIZE * 2.6)
	column.add_child(_status)

	column.add_child(_build_pad())
	column.add_child(_build_actions())
	_build_help_sheet()
	_build_settings_sheet()


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	var title := _label(TITLE, TITLE_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_settings_button = _button("Settings", 0, TOUCH_MIN)
	_settings_button.pressed.connect(open_settings)
	row.add_child(_settings_button)
	_help_button = _button("?", TOUCH_MIN, TOUCH_MIN)
	_help_button.tooltip_text = "Help"
	_help_button.pressed.connect(open_help)
	row.add_child(_help_button)
	return row


# The settings sheet holds the usage-statistics switch. The telemetry kit adds it only in a build with
# config (releases); a dev build shows an empty sheet, and nothing is stored or sent.
func _build_settings_sheet() -> void:
	_settings_sheet = PanelContainer.new()
	_settings_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var sheet_style := StyleBoxFlat.new()
	sheet_style.bg_color = SHEET_FILL
	_settings_sheet.add_theme_stylebox_override("panel", sheet_style)
	_settings_sheet.visible = false
	add_child(_settings_sheet)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	_settings_sheet.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	margin.add_child(column)
	column.add_child(_label("Settings", TITLE_SIZE))
	Telemetry.switch_in(column)
	_settings_close = _button("Close", 0, TOUCH_MIN)
	_settings_close.pressed.connect(close_settings)
	column.add_child(_settings_close)


func _build_pad() -> Control:
	# Six buttons in one row: a narrower gap keeps the row (and so the screen) within 375 px.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", PAD_GAP)
	for d in range(1, PlayState.MAX_DIGIT + 1):
		var b := _button(str(d), TOUCH_MIN, TOUCH_MIN)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(press_digit.bind(d))
		_digit_buttons.append(b)
		row.add_child(b)
	_clear_button = _button("Clear", TOUCH_MIN, TOUCH_MIN)
	_clear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_button.pressed.connect(press_clear)
	row.add_child(_clear_button)
	return row


func _build_actions() -> Control:
	# Two columns, so the four actions keep their width at 375 px without pushing the screen wider.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_undo_button = _action("Undo", press_undo)
	_hint_button = _action("Hint", press_hint)
	_restart_button = _action("Restart", press_restart)
	_next_button = _action("Next", press_next)
	for b in [_undo_button, _hint_button, _restart_button, _next_button]:
		grid.add_child(b)
	return grid


func _action(text: String, handler: Callable) -> Button:
	var b := _button(text, 0, TOUCH_MIN)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(handler)
	return b


func _build_help_sheet() -> void:
	_help_sheet = PanelContainer.new()
	_help_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var sheet_style := StyleBoxFlat.new()
	sheet_style.bg_color = SHEET_FILL
	_help_sheet.add_theme_stylebox_override("panel", sheet_style)
	_help_sheet.visible = false
	add_child(_help_sheet)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_sheet.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	scroll.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	column.add_child(_label("How to play", TITLE_SIZE))
	for line in STEPS:
		var step := _label(line, TEXT_SIZE)
		step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(step)
	column.add_child(_label("Key", TITLE_SIZE))
	for line in KEY:
		var key := _label(line, TEXT_SIZE)
		key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(key)
	column.add_child(_label("Why the last hint", TITLE_SIZE))
	_why_label = _label(WHY_EMPTY, TEXT_SIZE)
	_why_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_why_label)
	_help_close = _button("Close", 0, TOUCH_MIN)
	_help_close.pressed.connect(close_help)
	column.add_child(_help_close)


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	return l


func _button(text: String, min_w: float, min_h: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_font_size_override("font_size", TEXT_SIZE)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_disabled_color", INK_DIM)
	b.add_theme_stylebox_override("normal", _box(BUTTON_FILL, Color.TRANSPARENT))
	b.add_theme_stylebox_override("hover", _box(BUTTON_FILL, Color.TRANSPARENT))
	b.add_theme_stylebox_override("pressed", _box(BUTTON_PRESSED, Color.TRANSPARENT))
	b.add_theme_stylebox_override("disabled", _box(BUTTON_FILL, Color.TRANSPARENT))
	b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS_INK))
	return b


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(8)
	s.set_content_margin_all(6)
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s
