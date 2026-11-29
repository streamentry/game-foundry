extends Control
## Monsoon Arcology: a turn-based sliding merge whose climate rewrites the rules.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")
const Progress = preload("res://scripts/progress.gd")
const TileView = preload("res://scripts/tile_view.gd")
const SeasonIcon = preload("res://scripts/season_icon.gd")

const TITLE: String = "Monsoon Arcology"
const SWIPE_MIN: float = 40.0
const TILE_PX: float = 86.0
const PAPER: Color = Color("#EEF3E6")
const TINTS: Dictionary = {
	"temperate": Color("#EEF3E6"),
	"heatwave": Color("#F6E9D0"),
	"monsoon": Color("#DCE9EE"),
	"solar": Color("#F7F0C4"),
}
const INK: Color = Color("#1D3A2F")
const BUTTON: Color = Color("#2F5D4A")
const BUTTON_INK: Color = Color("#F4F8EE")
const PRIMARY: Color = Color("#E9A23B")
const DISABLED: Color = Color("#9FB0A3")
const FOCUS: Color = Color("#B5561B")
const HOW_TO: String = "Swipe the board, press an arrow button, or use the arrow keys or W A S D. Two equal plants merge into the next growth stage. Water merges only with Water.\n\nThe climate changes every 15 moves that change the board:\n- Temperate: standard rules.\n- Heatwave: plants in the top row wilt one stage unless they touch Water. Seeds in the top row die.\n- Monsoon: a Down swipe is a mudslide. Seeds directly below a plant of tier 3 or more are crushed, and the board slides twice. Water appears more often.\n- Solar Bloom: merges jump two stages.\n\nA swipe that moves nothing spawns nothing and does not advance the season. Undo is unlimited. There is no timer. Reach an Arcology (tier 10) to win, then keep growing if you like."

var progress: Dictionary = {}
var game: Dictionary = {}
var history: Array = []
var tiles: Array = []
var background: ColorRect
var board_frame: PanelContainer
var score_label: Label
var best_label: Label
var moves_label: Label
var message_label: Label
var season_icon: SeasonIcon
var season_name_label: Label
var rule_label: Label
var forecast_label: Label
var undo_button: Button
var reduce_check: CheckButton
var over_body: Label
var column: VBoxContainer
var overlays: Dictionary = {}
var _swiping: bool = false
var _swipe_start: Vector2 = Vector2.ZERO


func _ready() -> void:
	progress = Progress.load_saved(_new_seed())
	game = progress["game"]
	_build_ui()
	_refresh([])
	if bool(game["over"]):
		_refresh_over_text()
		_show("over")


## Pure: the direction for a drag, or "" when it is shorter than the swipe minimum.
static func swipe_direction(delta: Vector2) -> String:
	if maxf(absf(delta.x), absf(delta.y)) < SWIPE_MIN:
		return ""
	if absf(delta.x) >= absf(delta.y):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.y > 0.0 else "up"


## Applies one swipe from the player. Overlays block play; a no-op move says so.
func _try_move(direction: String) -> void:
	if _overlay_open() or bool(game["over"]):
		return
	var previous: Array = game["grid"]
	var result: Dictionary = Rules.apply_move(game, direction)
	if not bool(result["changed"]):
		_message("Nothing moves %s. Try another direction." % direction.to_lower())
		return
	history.append(game)
	game = result["state"]
	_commit()
	_refresh(previous)
	_announce(result["events"])
	if bool(result["events"]["won_now"]):
		_show("win")
	if bool(game["over"]):
		_refresh_over_text()
		_show("over")


func _undo() -> void:
	if history.is_empty():
		_message("Nothing to undo yet.")
		return
	game = history.pop_back()
	_commit()
	_refresh([])
	_hide_overlays()
	_message("Undone. The climate has rewound too.")


func _restart() -> void:
	game = Rules.new_game(_new_seed())
	history.clear()
	_commit()
	_refresh([])
	_hide_overlays()
	_message("New run started.")


func _commit() -> void:
	progress = Progress.record(progress, game)
	Progress.save(progress)


func _on_reduce_toggled(on: bool) -> void:
	progress["reduce_motion"] = on
	Progress.save(progress)


func _input(event: InputEvent) -> void:
	if _overlay_open():
		return
	if event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo:
			var direction: String = _key_direction(key.keycode)
			if direction != "":
				get_viewport().set_input_as_handled()
				_try_move(direction)
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_handle_pointer(event)


func _key_direction(code: int) -> String:
	match code:
		KEY_UP, KEY_W:
			return "up"
		KEY_DOWN, KEY_S:
			return "down"
		KEY_LEFT, KEY_A:
			return "left"
		KEY_RIGHT, KEY_D:
			return "right"
	return ""


func _handle_pointer(event: InputEvent) -> void:
	var pressed: bool = false
	var position: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		pressed = mouse.pressed
		position = mouse.position
	else:
		var touch: InputEventScreenTouch = event
		pressed = touch.pressed
		position = touch.position
	if pressed:
		if not _swiping and board_frame.get_global_rect().has_point(position):
			_swiping = true
			_swipe_start = position
	elif _swiping:
		_swiping = false
		var direction: String = swipe_direction(position - _swipe_start)
		if direction != "":
			_try_move(direction)


func _new_seed() -> int:
	return randi()


func _build_ui() -> void:
	background = ColorRect.new()
	background.color = PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var frame: MarginContainer = MarginContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(frame)
	for kv in [["margin_left", 12], ["margin_right", 12], ["margin_top", 10], ["margin_bottom", 12]]:
		frame.add_theme_constant_override(kv[0], kv[1])
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	frame.add_child(column)
	column.add_child(_build_header())
	column.add_child(_build_banner())
	column.add_child(_build_board())
	message_label = _label("", 16, INK, true)
	column.add_child(message_label)
	column.add_child(_build_actions())
	column.add_child(_build_arrows())
	_build_overlays()


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_label(TITLE, 22))
	moves_label = _label("", 16)
	left.add_child(moves_label)
	row.add_child(left)
	var right: VBoxContainer = VBoxContainer.new()
	score_label = _label("", 22)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	best_label = _label("", 16)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(score_label)
	right.add_child(best_label)
	row.add_child(right)
	return row


func _build_banner() -> Control:
	var banner: PanelContainer = PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _panel(Color(1, 1, 1, 0.8), 12))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	banner.add_child(row)
	season_icon = SeasonIcon.new()
	season_icon.custom_minimum_size = Vector2(60, 60)
	row.add_child(season_icon)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	season_name_label = _label("", 22)
	rule_label = _label("", 16, INK, true)
	forecast_label = _label("", 16)
	column.add_child(season_name_label)
	column.add_child(rule_label)
	column.add_child(forecast_label)
	row.add_child(column)
	return banner


func _build_board() -> Control:
	var center: CenterContainer = CenterContainer.new()
	board_frame = PanelContainer.new()
	board_frame.add_theme_stylebox_override("panel", _panel(Color("#2E4A3D"), 8))
	board_frame.accessibility_name = "Board. Swipe or use the arrow buttons."
	var grid: GridContainer = GridContainer.new()
	grid.columns = Rules.SIZE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in range(Rules.CELLS):
		var tile: TileView = TileView.new()
		tile.custom_minimum_size = Vector2(TILE_PX, TILE_PX)
		tiles.append(tile)
		grid.add_child(tile)
	board_frame.add_child(grid)
	center.add_child(board_frame)
	return center


func _build_actions() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var first: HBoxContainer = _row()
	undo_button = _button("Undo", _undo)
	first.add_child(undo_button)
	first.add_child(_button("New run", _ask_restart))
	column.add_child(first)
	var second: HBoxContainer = _row()
	second.add_child(_button("How to play", _show.bind("howto")))
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48)
	reduce_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reduce_check.add_theme_font_size_override("font_size", 16)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_check.add_theme_color_override(mode, INK)
	reduce_check.button_pressed = bool(progress["reduce_motion"])
	reduce_check.toggled.connect(_on_reduce_toggled)
	second.add_child(reduce_check)
	column.add_child(second)
	return column


func _build_arrows() -> Control:
	var row: HBoxContainer = _row()
	for pair in [["Left", "left"], ["Up", "up"], ["Down", "down"], ["Right", "right"]]:
		var button: Button = _button(pair[0], _try_move.bind(pair[1]))
		button.custom_minimum_size = Vector2(0, 56)
		row.add_child(button)
	return row


func _build_overlays() -> void:
	_make_overlay("howto", "How to play", HOW_TO, [["Got it", _hide_overlays]], true)
	_make_overlay("win", "Arcology grown", "Your first tier 10 Arcology is standing. Keep growing toward Living City, or start a new run.", [["Keep growing", _hide_overlays], ["New run", _ask_restart]], false)
	over_body = _make_overlay("over", "No moves left", "", [["Undo", _undo], ["New run", _ask_restart]], false)
	_make_overlay("confirm", "Start a new run?", "This board and its score are cleared. Your best scores stay on this device.", [["Cancel", _hide_overlays], ["New run", _restart]], false)


## Builds one modal. Returns its body label so the text can be updated later.
func _make_overlay(key: String, heading: String, body: String, actions: Array, scroll: bool) -> Label:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(340, 0)
	panel.add_theme_stylebox_override("panel", _panel(Color("#F8FBF3"), 18))
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(_label(heading, 22, INK, true))
	var body_label: Label = _label(body, 16, INK, true)
	if scroll:
		var holder: ScrollContainer = ScrollContainer.new()
		holder.custom_minimum_size = Vector2(0, 420)
		holder.add_child(body_label)
		body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(holder)
	else:
		column.add_child(body_label)
	for action in actions:
		column.add_child(_button(action[0], action[1]))
	add_child(root)
	overlays[key] = root
	return body_label


func _show(key: String) -> void:
	_hide_overlays()
	overlays[key].visible = true


func _hide_overlays() -> void:
	for key in overlays:
		overlays[key].visible = false


func _overlay_open() -> bool:
	for key in overlays:
		if overlays[key].visible:
			return true
	return false


func _ask_restart() -> void:
	_show("confirm")


func _refresh_over_text() -> void:
	over_body.text = "Run score %d, highest tier %d. Undo a move, or start a new run." % [int(game["score"]), int(game["max_tier"])]


## Redraws everything from `game`. `previous` is the grid before the move, used
## to pop newly changed tiles (skipped under Reduce motion or on a fresh load).
func _refresh(previous: Array) -> void:
	var moves: int = int(game["moves"])
	var season: String = Climate.season_at(moves)
	background.color = TINTS.get(season, PAPER)
	season_icon.set_season(season)
	season_name_label.text = Climate.season_name(season)
	rule_label.text = Climate.rule_line(season)
	var next: Dictionary = Climate.forecast(moves)
	var turns: String = "move" if int(next["moves_until"]) == 1 else "moves"
	forecast_label.text = "Next: %s in %d %s" % [next["name"], int(next["moves_until"]), turns]
	score_label.text = "Score %d" % int(game["score"])
	best_label.text = "Best %d, top tier %d" % [int(progress["best_score"]), int(progress["best_tier"])]
	moves_label.text = "Move %d" % moves
	var grid: Array = game["grid"]
	var animate: bool = not previous.is_empty() and not bool(progress["reduce_motion"])
	for i in range(Rules.CELLS):
		var cell: Variant = grid[i]
		var tile: TileView = tiles[i]
		if cell == null:
			tile.set_cell("", 0)
		else:
			tile.set_cell(str(cell["kind"]), int(cell["tier"]))
			if animate and previous[i] != cell:
				_pop(tile)
	undo_button.disabled = history.is_empty()


func _announce(events: Dictionary) -> void:
	var parts: Array = []
	if bool(events["season_changed"]):
		parts.append("%s arrives." % Climate.season_name(str(events["season"])))
	if int(events["wilted"]) > 0:
		parts.append("%d plant(s) wilted." % int(events["wilted"]))
	if int(events["crushed"]) > 0:
		parts.append("Mudslide crushed %d Seed(s)." % int(events["crushed"]))
	if bool(events["won_now"]):
		parts.append("An Arcology has grown!")
	if int(events["gained"]) > 0:
		parts.append("+%d" % int(events["gained"]))
	_message(" ".join(parts) if not parts.is_empty() else "Moved.")


func _message(text_value: String) -> void:
	message_label.text = text_value


func _pop(tile: Control) -> void:
	tile.pivot_offset = tile.size * 0.5
	tile.scale = Vector2(0.86, 0.86)
	var tween: Tween = create_tween()
	tween.tween_property(tile, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	return row


## Short labels never wrap, so a narrow column cannot squeeze them to one letter per line.
func _label(text_value: String, px: int, color: Color = INK, wrap: bool = false) -> Label:
	var item: Label = Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _button(title: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	_style_button(button, PRIMARY if title == "New run" else BUTTON, INK if title == "New run" else BUTTON_INK)
	button.pressed.connect(callback)
	return button


func _style_button(item: Button, bg: Color, ink: Color) -> void:
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = INK
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	item.add_theme_stylebox_override("normal", shape)
	var hover: StyleBoxFlat = shape.duplicate()
	hover.bg_color = bg.lightened(0.08)
	item.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = shape.duplicate()
	pressed.bg_color = bg.darkened(0.12)
	item.add_theme_stylebox_override("pressed", pressed)
	var disabled: StyleBoxFlat = shape.duplicate()
	disabled.bg_color = DISABLED
	item.add_theme_stylebox_override("disabled", disabled)
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(mode, ink)
	item.add_theme_color_override("font_disabled_color", INK)


func _panel(bg: Color, margin: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(16)
	style.set_content_margin_all(margin)
	return style
