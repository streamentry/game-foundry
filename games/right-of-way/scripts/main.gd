extends Control
## Right of Way: a turn-based sliding merge puzzle where every vehicle has an axis.
## Builds its whole UI in code. Rules live in rules.gd; this file wires input,
## the board, the display settings and the QA hooks.

const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const CellView = preload("res://scripts/cell_view.gd")
const Gesture = preload("res://scripts/gesture.gd")
const Settings = preload("res://scripts/settings.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const TITLE: String = "Right of Way"
const CELL_PX: int = 84
const GAP_PX: int = 4
const CUE_SECONDS: float = 0.9
const BUTTON_HEIGHT: float = 48.0
const COLUMN_GAP: int = 8
const STATUS_MIN_HEIGHT: float = 44.0
const AUTOPLAY_ENV: String = "QA_AUTOPLAY"
const QA_SEED: int = 20261129
const AUTOPLAY_GAP_SECONDS: float = 0.3
const AUTOPLAY_FRAME_LIMIT: int = 12
const SWIPE_TRAVEL_PX: float = 140.0
const DRAG_STEPS: int = 6
const DIRECTION_KEYS: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}
const GESTURE_NONE: int = 0
const GESTURE_TOUCH: int = 1
const GESTURE_MOUSE: int = 2

## Every sentence and template a player can read. tests/test_glyphs.gd checks each one.
const HOW_TO: String = "Swipe, press an arrow button, or use the arrow keys or WASD. Every vehicle has an axis: H moves left and right, V moves up and down, and Free moves both ways. A vehicle off its axis is a wall for that swipe.\n\nEqual tiers merge whatever their axis. The merged tile keeps the axis of the tile that was already in place. Each tile merges at most once per swipe.\n\nOverrides never move. The first vehicle that reaches one uses it up, becomes Free, and stops in its cell.\n\nThe ring marks the roundabout. A tile that ends a swipe on it turns from H to V or from V to H. Free stays Free.\n\nNew tiles are usually a Scooter, sometimes an E-Bike, and now and then an Override.\n\nHint names one good swipe and outlines its arrow; it never plays for you. Tier 8 is the top. The game ends when no swipe can change the board. Undo is unlimited. No timer, no account, no ads: progress stays on this device."
const MSG_START: String = "Swipe on the board, press an arrow, or use the arrow keys."
const MSG_NEW_GAME: String = "New game. Swipe or press an arrow key."
const MSG_UNDO: String = "Undid the last move."
const MSG_OVER: String = "No swipe is left. Undo, or start a new game."
const MSG_GAME_OVER: String = "Game over."
const MSG_HINT_TEMPLATE_MERGE: String = "Hint: %s merges %d %s for %d points."
const MSG_HINT_TEMPLATE_SLIDE: String = "Hint: %s keeps the most room free."
const MSG_HINT_NONE: String = MSG_OVER
const MSG_SAVE_RESET_KEPT: String = "Your saved game could not be read, so a new one started. Your best score is kept."
const MSG_SAVE_RESET_LOST: String = "Your saved game could not be read, so a new one started."
const MSG_NEW_VEHICLE_TEMPLATE: String = "New on your street: %s, tier %d."
## Tiers 1 and 2 spawn directly, so the first arrival of a higher tier is the only one noted.
const SPAWN_TOP_TIER: int = 2
const GARAGE_TITLE: String = "Your garage"
const GARAGE_REACHED_TEMPLATE: String = "Tier %d: %s"
const GARAGE_LOCKED_TEMPLATE: String = "Tier %d: not reached yet"
const MSG_PAIR: String = "pair"
const MSG_PAIRS: String = "pairs"
const MSG_REFUSED_TEMPLATE: String = "Nothing can move %s. Try another way."
const MSG_MOVED_TEMPLATE: String = "Swiped %s. %d tiles stayed put."
const SCORE_TEMPLATE: String = "Score %d"
const STATS_TEMPLATE: String = "Best %d    Moves %d"
const OVER_TEMPLATE: String = "No swipe can change the board. Final score: %d."
const CONFIRM_TEXT: String = "The board resets and undo history is cleared. Your best score is kept."
const CONFIRM_OK: String = "Start new game"
const SIZE_LABEL: String = "Text size"
const REDUCE_LABEL: String = "Reduce motion"

var data: Dictionary = {}
var game: Dictionary = {}
var history: Array = []
var cells: Array = []
var reduce_motion: bool = false
var text_scale: float = 1.0
var persist: bool = true
var autoplay_started: bool = false
var scroll: ScrollContainer
var board_panel: PanelContainer
var status_label: Label
var action_grid: GridContainer
var score_label: Label
var stats_label: Label
var undo_button: Button
var hint_button: Button
var arrow_buttons: Array = []
var hint_dir: String = ""
var over_text: Label
var garage_label: Label
var over_holder: Control
var help_holder: Control
var confirm_dialog: ConfirmationDialog
var reduce_check: CheckButton
var text_size_buttons: Array = []
var gesture_kind: int = GESTURE_NONE
var gesture_touch_index: int = -1
var press_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	var loaded: Dictionary = Progress.load_report()
	data = loaded["data"]
	game = data["game"]
	var prefs: Dictionary = Settings.load_saved()
	reduce_motion = bool(prefs["reduce_motion"])
	text_scale = float(prefs["text_scale"])
	_build_ui()
	_apply_text_scale()
	_sync_text_size_buttons()
	_refresh()
	var notice: String = _reset_notice(str(loaded["reset"]))
	if notice != "":
		_say(notice)
	_maybe_start_autoplay()


## The status line for a save that could not be read at launch; "" when nothing was lost.
static func _reset_notice(reset: String) -> String:
	if reset == Progress.RESET_GAME:
		return MSG_SAVE_RESET_KEPT
	if reset == Progress.RESET_ALL:
		return MSG_SAVE_RESET_LOST
	return ""


## The garage list for the How to play overlay: every tier, reached or locked.
static func garage_text(top_tier: int) -> String:
	var lines := PackedStringArray()
	for t in range(1, Rules.TIER_MAX + 1):
		if t <= top_tier:
			lines.append(GARAGE_REACHED_TEMPLATE % [t, Rules.name_of(t)])
		else:
			lines.append(GARAGE_LOCKED_TEMPLATE % t)
	return "\n".join(lines)


# ------------------------------------------------------------------ building

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Palette.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 14)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", COLUMN_GAP)
	margin.add_child(column)
	column.add_child(_header())
	column.add_child(_score_row())
	status_label = _label("", 16)
	status_label.custom_minimum_size = Vector2(0, STATUS_MIN_HEIGHT)
	column.add_child(status_label)
	column.add_child(_build_board())
	column.add_child(_arrow_row())
	column.add_child(_action_row())
	column.add_child(_settings_block())
	_build_overlays()


func _build_overlays() -> void:
	confirm_dialog = ConfirmationDialog.new()
	confirm_dialog.dialog_text = CONFIRM_TEXT
	confirm_dialog.ok_button_text = CONFIRM_OK
	confirm_dialog.set_meta("base_font", 16)
	confirm_dialog.add_theme_font_size_override("font_size", _font(16))
	confirm_dialog.confirmed.connect(_restart)
	add_child(confirm_dialog)
	var help_parts: Dictionary = _overlay()
	help_holder = help_parts["layer"]
	var help_column: VBoxContainer = help_parts["column"]
	help_column.add_child(_label("How to play", 22, Palette.ACCENT))
	help_column.add_child(_label(HOW_TO, 16))
	help_column.add_child(_label(GARAGE_TITLE, 22, Palette.ACCENT))
	garage_label = _label("", 16)
	help_column.add_child(garage_label)
	help_column.add_child(_button("Close", _toggle_help, true, "Close how to play"))
	var over_parts: Dictionary = _overlay()
	over_holder = over_parts["layer"]
	var over_column: VBoxContainer = over_parts["column"]
	over_column.add_child(_label("Game over", 22, Palette.ACCENT))
	over_text = _label("", 16)
	over_column.add_child(over_text)
	over_column.add_child(_button("Undo last move", _undo, false, "Undo last move"))
	over_column.add_child(_button("New game", _ask_restart, true, "Start a new game"))


func _header() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(_label("NIGHT STREET MAP", 16, Palette.ACCENT))
	box.add_child(_label(TITLE, 26))
	return box


## Score on one line, best and moves under it. Stacked, so no label has to wrap
## in a narrow slot at 150% text.
func _score_row() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	score_label = _label("", 18)
	score_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	stats_label = _label("", 16, Palette.MUTED)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(score_label)
	box.add_child(stats_label)
	return box


func _build_board() -> Control:
	board_panel = PanelContainer.new()
	board_panel.add_theme_stylebox_override("panel", _board_style())
	board_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	board_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.columns = Rules.SIZE
	grid.add_theme_constant_override("h_separation", GAP_PX)
	grid.add_theme_constant_override("v_separation", GAP_PX)
	board_panel.add_child(grid)
	cells.clear()
	for _i in Rules.CELLS:
		var cell := CellView.new()
		cell.custom_minimum_size = Vector2(CELL_PX, CELL_PX)
		grid.add_child(cell)
		cells.append(cell)
	return board_panel


## One row of four arrows, so the whole screen fits a 414 by 896 phone.
func _arrow_row() -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	for pair in [["Left", "left"], ["Up", "up"], ["Down", "down"], ["Right", "right"]]:
		var arrow: Button = _button(pair[0], _move.bind(pair[1]), false, "Swipe %s" % pair[1])
		arrow.set_meta("dir", pair[1])
		arrow_buttons.append(arrow)
		grid.add_child(arrow)
	return grid


func _action_row() -> Control:
	action_grid = GridContainer.new()
	var grid: GridContainer = action_grid
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	undo_button = _button("Undo", _undo, false, "Undo last move")
	grid.add_child(undo_button)
	hint_button = _button("Hint", _hint, false, "Hint: suggest one swipe")
	grid.add_child(hint_button)
	grid.add_child(_button("Restart", _ask_restart, false, "Restart game"))
	grid.add_child(_button("Rules", _toggle_help, false, "How to play"))
	return grid


## Reduce motion on its own row, the usage statistics switch (only with telemetry config),
## then the Text size control with its three sizes.
func _settings_block() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	reduce_check = CheckButton.new()
	reduce_check.text = REDUCE_LABEL
	reduce_check.accessibility_name = REDUCE_LABEL
	reduce_check.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	reduce_check.set_meta("base_font", 17)
	reduce_check.add_theme_font_size_override("font_size", _font(17))
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_check.add_theme_color_override(mode, Palette.INK)
	reduce_check.button_pressed = reduce_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	box.add_child(reduce_check)
	Telemetry.switch_after(reduce_check)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := _label(SIZE_LABEL, 17)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for option in Settings.TEXT_SCALES:
		var percent: int = roundi(float(option) * 100.0)
		var button := _button("%d%%" % percent, _set_text_scale.bind(option), false, "")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		text_size_buttons.append(button)
	box.add_child(row)
	return box


## Full-screen dimmed layer with a centred card that scrolls when text is large.
## Returns {layer, column}. The layer blocks touches underneath while visible.
func _overlay() -> Dictionary:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := ScrollContainer.new()
	sheet.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		frame.add_theme_constant_override(side, 16)
	sheet.add_child(frame)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(344, 0)
	card.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	return {"layer": layer, "column": column}


func _label(value: String, px: int, color: Color = Palette.INK) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.set_meta("base_font", px)
	item.add_theme_font_size_override("font_size", _font(px))
	item.add_theme_color_override("font_color", color)
	return item


func _button(title_text: String, cb: Callable, primary: bool, spoken: String) -> Button:
	var button := Button.new()
	button.text = title_text
	button.accessibility_name = spoken if spoken != "" else title_text
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("base_font", 17)
	button.add_theme_font_size_override("font_size", _font(17))
	_style_button(button, Palette.ACCENT if primary else Palette.BUTTON, Palette.DARK_INK if primary else Palette.INK)
	button.pressed.connect(cb)
	return button


func _style_button(item: Button, bg: Color, ink: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = Palette.ROAD_CELL
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Palette.ACCENT
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		item.add_theme_color_override(mode, ink)


func _board_style() -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.ROAD
	shape.border_color = Palette.ROAD_CELL
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(18)
	shape.set_content_margin_all(8)
	shape.shadow_color = Color(0, 0, 0, 0.35)
	shape.shadow_size = 8
	shape.shadow_offset = Vector2(0, 4)
	return shape


func _panel_style() -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.PANEL
	shape.border_color = Palette.ACCENT
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(18)
	return shape


# ------------------------------------------------------------------ text size

## Font size in px for a base size at the current text scale.
func _font(base_px: int) -> int:
	return roundi(float(base_px) * text_scale)


## Re-applies every font size from its base size. Controls carry a "base_font"
## meta (their 100% size), so one walk covers the whole tree, cells included.
func _apply_text_scale() -> void:
	for node in find_children("*", "", true, false):
		if node.has_meta("base_font") and node.has_method("add_theme_font_size_override"):
			node.call("add_theme_font_size_override", "font_size", _font(int(node.get_meta("base_font"))))
	for cell in cells:
		(cell as CellView).set_names_shown(text_scale <= 1.0)
	# Four action labels fit one row at 100%; above 100% they take two rows.
	action_grid.columns = 4 if text_scale <= 1.0 else 2


func _set_text_scale(value: float) -> void:
	text_scale = Settings.valid_scale(value)
	_apply_text_scale()
	_sync_text_size_buttons()
	_save_settings()


func _sync_text_size_buttons() -> void:
	for i in range(text_size_buttons.size()):
		var button: Button = text_size_buttons[i]
		var option: float = float(Settings.TEXT_SCALES[i])
		var selected: bool = is_equal_approx(option, text_scale)
		var percent: int = roundi(option * 100.0)
		button.accessibility_name = "Text size %d percent%s" % [percent, ", selected" if selected else ""]
		_style_button(button, Palette.ACCENT if selected else Palette.BUTTON,
			Palette.DARK_INK if selected else Palette.INK)


# ------------------------------------------------------------------ state

func _refresh() -> void:
	var tiles: Array = game["cells"]
	var roundabout: int = int(game["roundabout"])
	for i in Rules.CELLS:
		cells[i].show_tile(tiles[i], i == roundabout)
		cells[i].set_spoken(_cell_label(i, tiles[i], i == roundabout))
	score_label.text = SCORE_TEMPLATE % int(game["score"])
	stats_label.text = STATS_TEMPLATE % [int(data["best"]), int(game["moves"])]
	undo_button.disabled = history.is_empty()
	over_text.text = OVER_TEMPLATE % int(game["score"])
	garage_label.text = garage_text(int(data.get("top_tier", 0)))
	over_holder.visible = bool(game["over"])
	reduce_check.set_pressed_no_signal(reduce_motion)


## Spoken name for one cell, e.g. "Row 2, column 3: E-Bike, tier 2, moves up-down".
func _cell_label(index: int, t: Variant, is_roundabout: bool) -> String:
	var place: String = "Row %d, column %d" % [index / Rules.SIZE + 1, index % Rules.SIZE + 1]
	var extra: String = ", roundabout" if is_roundabout else ""
	if t == null:
		return "%s: empty%s" % [place, extra]
	if t["kind"] == "override":
		return "%s: override wall%s" % [place, extra]
	return "%s: %s, tier %d, %s%s" % [place, Rules.name_of(int(t["tier"])), int(t["tier"]),
		Rules.axis_word(str(t["axis"])), extra]


## Visual cues only: arrivals pop, refused tiles get the blocked cue.
func _animate(before: Dictionary, after: Dictionary) -> void:
	var was: Array = before["cells"]
	var now: Array = after["cells"]
	for i in Rules.CELLS:
		if now[i] != null and (was[i] == null or int(was[i]["tier"]) != int(now[i]["tier"])):
			cells[i].pop_in(reduce_motion)
	for c in after["blocked"]:
		cells[int(c)].flash_blocked(CUE_SECONDS, reduce_motion)


func _flash_refused(dir: String) -> void:
	for c in Rules.preview(game, dir)["blocked"]:
		cells[int(c)].flash_blocked(CUE_SECONDS, reduce_motion)


func _say(text: String) -> void:
	status_label.text = text


## The record is always updated in memory, so the garage and best stay right in QA runs;
## the file is written only while persist is on.
func _save() -> void:
	data = Progress.record(data, game)
	if not persist:
		return
	if not Progress.save(data):
		push_warning(TITLE + " could not save progress.")


func _save_settings() -> void:
	if not persist:
		return
	if not Settings.save(reduce_motion, text_scale):
		push_warning(TITLE + " could not save display settings.")


func _move(dir: String) -> void:
	if bool(game["over"]):
		_say(MSG_OVER)
		return
	var next: Dictionary = Rules.apply_move(game, dir)
	if not bool(next["changed"]):
		_say(MSG_REFUSED_TEMPLATE % dir)
		_flash_refused(dir)
		return
	history.append(game)
	var before: Dictionary = game
	game = next
	# Read before _save raises top_tier, so only the first arrival of a tier is noted.
	var top_before: int = int(data.get("top_tier", 0))
	var newest: int = Progress.max_tier(next["cells"])
	var milestone: bool = newest > top_before and newest > SPAWN_TOP_TIER
	_mark_hint("")
	_save()
	_refresh()
	_animate(before, next)
	if milestone:
		_flash_tier(newest)
	if bool(game["over"]):
		_say(MSG_GAME_OVER)
	elif milestone:
		_say(MSG_NEW_VEHICLE_TEMPLATE % [Rules.name_of(newest), newest])
	else:
		_say(MSG_MOVED_TEMPLATE % [dir, next["blocked"].size()])


## Gold ring on every vehicle holding this tier.
func _flash_tier(tier: int) -> void:
	for i in Rules.CELLS:
		var t: Variant = game["cells"][i]
		if t != null and t["kind"] == "vehicle" and int(t["tier"]) == tier:
			cells[i].flash_milestone(CUE_SECONDS, reduce_motion)


func _undo() -> void:
	if history.is_empty():
		return
	game = history.pop_back()
	_mark_hint("")
	_save()
	_refresh()
	_say(MSG_UNDO)


func _restart() -> void:
	history.clear()
	game = Rules.new_game(Progress.new_seed())
	_mark_hint("")
	_save()
	_refresh()
	_say(MSG_NEW_GAME)


## Names one good swipe and marks its arrow. Reads only: the game, history, RNG
## and save are untouched.
func _hint() -> void:
	if bool(game["over"]):
		_say(MSG_OVER)
		return
	var h: Dictionary = Rules.hint(game)
	var dir: String = str(h["dir"])
	if dir == "":
		_mark_hint("")
		_say(MSG_HINT_NONE)
		return
	var word: String = dir.capitalize()
	var merges: int = int(h["merges"])
	if merges > 0:
		var noun: String = MSG_PAIR if merges == 1 else MSG_PAIRS
		_say(MSG_HINT_TEMPLATE_MERGE % [word, merges, noun, int(h["score"])])
	else:
		_say(MSG_HINT_TEMPLATE_SLIDE % word)
	_mark_hint(dir)


## Outlines the arrow for dir in the accent colour; "" clears every outline.
func _mark_hint(dir: String) -> void:
	hint_dir = dir
	for item in arrow_buttons:
		var button: Button = item
		var swipe: String = str(button.get_meta("dir"))
		_style_button(button, Palette.BUTTON, Palette.INK)
		if dir != "" and swipe == dir:
			for state in ["normal", "hover"]:
				var shape := button.get_theme_stylebox(state) as StyleBoxFlat
				shape.border_color = Palette.ACCENT
				shape.set_border_width_all(3)
			button.accessibility_name = "Swipe %s, suggested" % swipe
		else:
			button.accessibility_name = "Swipe %s" % swipe


## The direction the last Hint named, or "" when no suggestion is shown.
func hint_direction() -> String:
	return hint_dir


func _ask_restart() -> void:
	confirm_dialog.popup_centered()


func _toggle_help() -> void:
	help_holder.visible = not help_holder.visible


func _modal_open() -> bool:
	return help_holder.visible or confirm_dialog.visible


func _on_reduce_toggled(on: bool) -> void:
	reduce_motion = on
	_save_settings()


# ------------------------------------------------------------------ input

## Keys, board gestures and the swipe rule. Board gestures are handled here,
## before the GUI pass, so a swipe that starts on the board never scrolls the page.
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_handle_key(event as InputEventKey)
	elif event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_handle_mouse(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and gesture_kind == GESTURE_MOUSE:
		if ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			get_viewport().set_input_as_handled()


func _handle_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and help_holder.visible:
		_toggle_help()
		get_viewport().set_input_as_handled()
		return
	if _modal_open() or not DIRECTION_KEYS.has(key.keycode):
		return
	get_viewport().set_input_as_handled()
	_move(str(DIRECTION_KEYS[key.keycode]))


func _handle_touch(touch: InputEventScreenTouch) -> void:
	if touch.index != 0:
		return
	if touch.pressed:
		if gesture_kind == GESTURE_NONE and _can_start_at(touch.position):
			_begin_gesture(GESTURE_TOUCH, touch.position, touch.index)
			get_viewport().set_input_as_handled()
	elif gesture_kind == GESTURE_TOUCH and touch.index == gesture_touch_index:
		_end_gesture(touch.position)
		get_viewport().set_input_as_handled()


func _handle_drag(drag: InputEventScreenDrag) -> void:
	if gesture_kind == GESTURE_TOUCH and drag.index == gesture_touch_index:
		get_viewport().set_input_as_handled()


## Emulated mouse events from a touch arrive while a touch gesture is active,
## so they are ignored there and never start a second gesture.
func _handle_mouse(mouse: InputEventMouseButton) -> void:
	if mouse.pressed:
		if gesture_kind == GESTURE_NONE and _can_start_at(mouse.position):
			_begin_gesture(GESTURE_MOUSE, mouse.position, -1)
			get_viewport().set_input_as_handled()
	elif gesture_kind == GESTURE_MOUSE:
		_end_gesture(mouse.position)
		get_viewport().set_input_as_handled()


func _can_start_at(point: Vector2) -> bool:
	if board_panel == null or _modal_open():
		return false
	return board_panel.get_global_rect().has_point(point)


func _begin_gesture(kind: int, point: Vector2, touch_index: int) -> void:
	gesture_kind = kind
	gesture_touch_index = touch_index
	press_pos = point


## The release decides: a drag of at least 40 px along one axis is a swipe.
func _end_gesture(release_pos: Vector2) -> void:
	gesture_kind = GESTURE_NONE
	gesture_touch_index = -1
	var direction: String = Gesture.direction_for(release_pos - press_pos)
	if direction != "":
		_move(direction)


# ------------------------------------------------------------------ QA hooks

## QA hook: a fresh, deterministic run. Never loads or writes the saved game,
## and the best score and settings stay as they are.
func qa_reset(seed_value: int) -> void:
	persist = false
	help_holder.visible = false
	over_holder.visible = false
	confirm_dialog.hide()
	history.clear()
	game = Rules.new_game(seed_value)
	_mark_hint("")
	_say(MSG_NEW_GAME)
	_refresh()


## QA hook: the same path as the Text size control. Not saved while persist is off,
## so QA captures never change the player's text size.
func qa_set_text_scale(value: float) -> void:
	_set_text_scale(value)


## QA hook: makes up to n changing moves through the normal move path.
func qa_play_moves(n: int) -> void:
	var made: int = 0
	var turn: int = 0
	var guard: int = 0
	while made < n and not bool(game["over"]) and guard < n * 8 + 8:
		guard += 1
		var dir: String = Rules.DIRECTIONS[turn % Rules.DIRECTIONS.size()]
		turn += 1
		if not bool(Rules.apply_move(game, dir)["changed"]):
			continue
		var before: int = int(game["moves"])
		_move(dir)
		if int(game["moves"]) > before:
			made += 1


## Debug builds only, and only when QA_AUTOPLAY holds a positive integer.
static func autoplay_moves(debug_build: bool, env_value: String) -> int:
	if not debug_build or not env_value.is_valid_int():
		return 0
	return maxi(0, env_value.to_int())


func _maybe_start_autoplay() -> void:
	var target: int = autoplay_moves(OS.is_debug_build(), OS.get_environment(AUTOPLAY_ENV))
	if target <= 0:
		return
	autoplay_started = true
	qa_reset(QA_SEED)
	_run_autoplay(target)


## Swipes only, through real touch events, so the path matches a finger. When a
## run ends before the target, a new run starts from the next seed, so exactly
## target changing moves are made in total.
func _run_autoplay(target: int) -> void:
	var made: int = 0
	var runs: int = 0
	var turn: int = 0
	var guard: int = 0
	while made < target and guard < target * 8 + 8:
		guard += 1
		if bool(game["over"]):
			runs += 1
			qa_reset(QA_SEED + runs)
			continue
		var dir: String = Rules.DIRECTIONS[turn % Rules.DIRECTIONS.size()]
		turn += 1
		if not bool(Rules.apply_move(game, dir)["changed"]):
			continue
		await get_tree().create_timer(AUTOPLAY_GAP_SECONDS).timeout
		var before: int = int(game["moves"])
		_inject_swipe(dir)
		await _await_move(before)
		if int(game["moves"]) > before:
			made += 1
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	# iOS does not route print() to the simulator log; the sim check polls this file.
	var marker := FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
	if marker != null:
		marker.store_string("moves=%d\n" % made)
		marker.close()


func _await_move(before: int) -> void:
	for _i in range(AUTOPLAY_FRAME_LIMIT):
		await get_tree().process_frame
		if int(game["moves"]) > before:
			return


func _inject_swipe(dir: String) -> void:
	var start: Vector2 = board_panel.get_global_rect().get_center()
	var travel: Vector2 = _vector_for(dir) * SWIPE_TRAVEL_PX
	_send_touch(start, true)
	var previous: Vector2 = start
	for step in range(1, DRAG_STEPS + 1):
		var here: Vector2 = start + travel * (float(step) / float(DRAG_STEPS))
		_send_drag(here, here - previous)
		previous = here
	_send_touch(previous, false)


## Input.parse_input_event takes window coordinates; the board is in canvas
## coordinates, so each point goes through the viewport transform first.
func _to_window(canvas_point: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_point


func _send_touch(at: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = _to_window(at)
	ev.pressed = down
	Input.parse_input_event(ev)


func _send_drag(at: Vector2, step: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = _to_window(at)
	ev.relative = step * get_viewport().get_final_transform().get_scale()
	Input.parse_input_event(ev)


static func _vector_for(dir: String) -> Vector2:
	match dir:
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		"up":
			return Vector2.UP
	return Vector2.DOWN
