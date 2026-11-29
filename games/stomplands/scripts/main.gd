extends Control
## Stomplands: a turn-based merge puzzle where your Giant crushes your own city.
const SafeArea = preload("res://scripts/safe_area.gd")
const Codes = preload("res://scripts/codes.gd")
const Giants = preload("res://scripts/giants.gd")
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")

const TITLE: String = "Stomplands"
const SETTINGS_PATH: String = "user://stomplands_settings.json"
const GUTTER: float = 16.0
const MAX_BOARD: float = 382.0
const KEY_MOVES: Dictionary = {
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
}
const ARROW_LABELS: Dictionary = {"up": "↑ Up", "down": "↓ Down", "left": "← Left", "right": "→ Right"}
const HOW_TO: String = "Swipe the city, press an arrow button, or use the arrow keys (or W, A, S, D). Every move slides all buildings and rubble toward that side.\n\nTwo Skyscrapers that meet hatch your Giant. It starts at power 3 and stands still on the move it appears. After that it steps one cell on every move, crushing buildings it walks onto.\n\nEach Skyscraper your Giant crushes adds 1 power. Buildings it crushes turn into Rubble behind it. A Giant cannot walk onto Rubble.\n\nIf your Giant walks into a Wild Giant, the higher power wins. The winner loses half the loser's power. A tie costs each Giant 1 power.\n\nRubble that meets Rubble vanishes for 10 points. A Wild Giant arrives every 25 moves after your first hatch.\n\nNo timer, no account, no ads. Undo is unlimited. Restart asks first."

var state: Dictionary = {}
var best: int = 0
var history: Array = []
var reduce_motion: bool = false
var scroll: ScrollContainer
var overlay: MarginContainer
var content: VBoxContainer
var board: BoardView
var score_label: Label
var best_label: Label
var giant_label: Label
var wild_label: Label
var hint_label: Label
var undo_button: Button
var reduce_toggle: CheckButton
var help_panel: PanelContainer
var over_panel: PanelContainer
var over_label: Label
var confirm: ConfirmationDialog
var arrows: Array = []


func _ready() -> void:
	var saved: Dictionary = Progress.load_saved()
	state = saved["game"]
	best = int(saved["best"])
	reduce_motion = _load_reduce_motion()
	_build_ui()
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()
	_refresh()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo or help_panel.visible:
		return
	if KEY_MOVES.has(key.keycode):
		_move(String(KEY_MOVES[key.keycode]))
		get_viewport().set_input_as_handled()


func _move(dir: String) -> void:
	if bool(state["over"]) or help_panel.visible:
		return
	var next: Dictionary = Rules.apply_move(state, dir)
	if not bool(next["changed"]):
		return
	history.append(state)
	state = next
	best = maxi(best, int(state["score"]))
	_save()
	_refresh()
	if not reduce_motion:
		board.pulse()


func _undo() -> void:
	if history.is_empty():
		return
	state = history.pop_back()
	_save()
	_refresh()


func _request_restart() -> void:
	confirm.popup_centered()


func _restart_now() -> void:
	history.clear()
	state = Progress.fresh_game()
	_save()
	_refresh()


func _show_help() -> void:
	help_panel.visible = true
	_refresh()


func _hide_help() -> void:
	help_panel.visible = false
	_refresh()


func _refresh() -> void:
	score_label.text = "Score %d" % int(state["score"])
	best_label.text = "Best %d" % best
	giant_label.text = _giant_text()
	wild_label.text = _wild_text()
	hint_label.text = _hint_text()
	board.show_state(state)
	undo_button.disabled = history.is_empty()
	var over: bool = bool(state["over"])
	for button: Button in arrows:
		button.disabled = over
	over_panel.visible = over
	over_label.text = "No move can change your city any more.\nScore %d. Best %d." % [
		int(state["score"]), best]


func _giant_text() -> String:
	var k: int = Giants.player_index(state)
	if k >= 0:
		var g: Dictionary = state["giants"][k]
		return "Your Giant: power %d" % int(g["power"])
	if int(state["hatch_move"]) < 0:
		return "No Giant yet. Merge two Skyscrapers to hatch one."
	return "Your Giant fell. The city is still yours to rebuild."


func _wild_text() -> String:
	var n: int = Rules.wild_countdown(state)
	if n < 0:
		return "Wild Giants arrive after your first hatch."
	if n == 0:
		return "A Wild Giant is arriving now."
	return "Wild Giant in %d move%s" % [n, "" if n == 1 else "s"]


func _hint_text() -> String:
	if bool(state["over"]):
		return "Game over. Start a new game to keep building."
	return "Swipe the board or press an arrow to slide the city."


func _save() -> void:
	if not Progress.save(best, state):
		push_warning(TITLE + " could not save local progress.")


func _fit_board() -> void:
	var width: float = get_viewport_rect().size.x - GUTTER * 2.0
	var side: float = minf(width, MAX_BOARD)
	board.custom_minimum_size = Vector2(side, side)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	# Scrolling is off so vertical swipes on the board are never taken by the scroller.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay = MarginContainer.new()
	overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(overlay)
	overlay.add_theme_constant_override("margin_left", 16)
	overlay.add_theme_constant_override("margin_right", 16)
	overlay.add_theme_constant_override("margin_top", 12)
	overlay.add_theme_constant_override("margin_bottom", 8)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	overlay.add_child(content)
	_build_hud()
	_build_board()
	_build_pad()
	_build_actions()
	_build_panels()
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Start a new game? Your city and this score will be lost."
	confirm.ok_button_text = "Restart"
	add_child(confirm)
	confirm.confirmed.connect(_restart_now)


func _build_hud() -> void:
	var row := HBoxContainer.new()
	content.add_child(row)
	score_label = _label("Score 0", 26)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(score_label)
	best_label = _label("Best 0", 18, Palette.ACCENT_TEXT)
	row.add_child(best_label)
	giant_label = _label("", 16)
	content.add_child(giant_label)
	wild_label = _label("", 16)
	content.add_child(wild_label)
	hint_label = _label("", 16)
	content.add_child(hint_label)


func _build_board() -> void:
	var center := CenterContainer.new()
	content.add_child(center)
	board = BoardView.new()
	board.swipe.connect(_move)
	center.add_child(board)


func _build_pad() -> void:
	var top := HBoxContainer.new()
	top.add_child(_spacer())
	top.add_child(_arrow("up"))
	top.add_child(_spacer())
	content.add_child(top)
	var bottom := HBoxContainer.new()
	bottom.add_child(_arrow("left"))
	bottom.add_child(_arrow("down"))
	bottom.add_child(_arrow("right"))
	content.add_child(bottom)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	undo_button = _button("Undo", _undo, false)
	row.add_child(undo_button)
	row.add_child(_button("Restart", _request_restart, false))
	row.add_child(_button("How to play", _show_help, true))
	reduce_toggle = CheckButton.new()
	reduce_toggle.text = "Reduce motion"
	reduce_toggle.accessibility_name = "Reduce motion"
	reduce_toggle.custom_minimum_size = Vector2(0, 48)
	reduce_toggle.add_theme_font_size_override("font_size", 16)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_toggle.add_theme_color_override(mode, Palette.INK)
	reduce_toggle.button_pressed = reduce_motion
	reduce_toggle.toggled.connect(_on_reduce_toggled)
	content.add_child(reduce_toggle)


func _build_panels() -> void:
	help_panel = _panel()
	help_panel.visible = false
	overlay.add_child(help_panel)
	var help_col := VBoxContainer.new()
	help_col.add_theme_constant_override("separation", 10)
	help_panel.add_child(help_col)
	help_col.add_child(_label("How to play", 24))
	var help_scroll := ScrollContainer.new()
	help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help_col.add_child(help_scroll)
	help_scroll.add_child(_label(HOW_TO, 16))
	help_col.add_child(_button("Close", _hide_help, true))
	over_panel = _panel()
	over_panel.visible = false
	overlay.add_child(over_panel)
	var over_col := VBoxContainer.new()
	over_col.add_theme_constant_override("separation", 12)
	over_panel.add_child(over_col)
	over_col.add_child(_label("Game over", 24))
	over_label = _label("", 16)
	over_col.add_child(over_label)
	over_col.add_child(_button("New game", _restart_now, true))


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.PAPER
	shape.border_color = Palette.FRAME
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(14)
	shape.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", shape)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return panel


func _spacer() -> Control:
	var item := Control.new()
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


func _arrow(dir: String) -> Button:
	var button := _button(ARROW_LABELS[dir], _move.bind(dir), false)
	button.custom_minimum_size = Vector2(0, 52)
	arrows.append(button)
	return button


func _label(text_value: String, px: int, color: Color = Palette.INK) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _button(title: String, cb: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	var ink: Color = Palette.PAPER if primary else Palette.INK
	var bg: Color = Palette.BUTTON if primary else Palette.BUTTON_ALT
	_style(button, bg, ink)
	button.pressed.connect(cb)
	return button


func _style(item: Button, bg: Color, ink: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = Palette.FRAME
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.shadow_color = Color(0, 0, 0, 0.3)
	shape.shadow_size = 3
	shape.shadow_offset = Vector2(0, 2)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.06)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.shadow_size = 1
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Palette.FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		item.add_theme_color_override(mode, ink)


func _load_reduce_motion() -> bool:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return false
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return false
	return (parser.data as Dictionary).get("reduced_motion", false) == true


func _on_reduce_toggled(on: bool) -> void:
	reduce_motion = on
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning(TITLE + " could not save display settings.")
		return
	file.store_string(JSON.stringify({"reduced_motion": reduce_motion}))
	file.close()
