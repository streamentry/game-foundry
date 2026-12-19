extends Control
## The "?" help sheet: the rules in three drawn steps, a key for every mark on the
## board, and a "Why?" sentence for the last hint used on this board. It covers the
## play screen while open. Close, or a tap on the dimmed area, hides it and gives
## focus back to the control that had it. Hidden and ignoring input while closed.

signal closed

# Tokens copied from main.gd so the sheet matches the board.
const SURFACE := Color("#EFEADF")
const SURFACE_ALT := Color("#E2DACA")
const SURFACE_PRESSED := Color("#CFC4AE")
const GIVEN_TILE := Color("#D5CBB8")
const TILE_BORDER := Color("#BFB39A")
const INK := Color("#1C2D3A")
const INK_MUTED := Color("#4A5B66")
const BG := Color("#2F4858")
const ACCENT := Color("#EA6854")
const ACCENT_SOFT := Color("#F6B8A6")
const ERROR := Color("#A33A2C")
const FOCUS := Color("#1C2D3A")
const DIM := Color(0, 0, 0, 0.55)
const CLEAR := Color(0, 0, 0, 0)
const NO_HINT := "Ask for a hint and its reason shows here."
const MAX_WIDTH := 386.0
const SIDE := 14.0
const TOP := 24.0
const FADE_TIME := 0.18
const ILLUSTRATION := Vector2(128, 48)
const ICON := Vector2(28, 28)

## When true the sheet appears and disappears at once, with no fade.
var reduced_motion := false

var _scroll: ScrollContainer
var _why_label: Label
var _close_button: Button
var _return_focus: Control = null
var _fade: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()
	resized.connect(_fit)
	_fit()


## Shows the sheet. `why_text` is the last hint's sentence on this board ("" for none yet).
func open(why_text: String, return_focus: Control) -> void:
	_return_focus = return_focus if is_instance_valid(return_focus) else null
	_why_label.text = why_text if why_text != "" else tr(NO_HINT)
	_fit()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null
	if reduced_motion:
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", 1.0, FADE_TIME)
	_close_button.grab_focus()


## Hides the sheet and returns focus to the control that opened it.
func close() -> void:
	if not visible:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null
	modulate.a = 1.0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _return_focus != null and is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	closed.emit()


## A tap on the dimmed area (outside the card) closes the sheet.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			close()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Centred horizontally by _fit(); its edges leave the dim area showing on the sides.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll.anchor_left = 0.5
	_scroll.anchor_right = 0.5
	_scroll.anchor_top = 0.0
	_scroll.anchor_bottom = 1.0
	_scroll.offset_top = TOP
	_scroll.offset_bottom = -TOP
	add_child(_scroll)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(column)
	column.add_child(_spacer())

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_box())
	column.add_child(card)
	column.add_child(_spacer())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)

	body.add_child(_label(tr("How to play"), 22))
	body.add_child(_step_row(0, tr("Tap a square: blank → ring (0) → disc (1) → blank.")))
	body.add_child(_step_row(1, tr("Each row and column holds as many rings as discs, and never three of one kind in a row.")))
	body.add_child(_step_row(2, tr("No two finished rows, and no two finished columns, may be the same.")))

	body.add_child(_label(tr("Key"), 22))
	body.add_child(_key_row("ring", tr("Ring: the 0 token.")))
	body.add_child(_key_row("disc", tr("Disc: the 1 token.")))
	body.add_child(_key_row("clue", tr("Fixed clue: a starting token. It cannot change.")))
	body.add_child(_key_row("conflict", tr("Conflict: a red border marks the squares of a broken rule. The status line names the rule.")))
	body.add_child(_key_row("hint", tr("Hint: the squares it points at grow for a moment.")))
	body.add_child(_key_row("chapter", tr("Chapter pips: filled = solved, open ring = not yet, outer ring = this board.")))

	body.add_child(_label(tr("Why?"), 22))
	_why_label = _label(tr(NO_HINT), 16)
	_why_label.name = "WhyLabel"
	body.add_child(_why_label)

	body.add_child(_label(tr("Saves on this device, plays offline, no timer."), 16, INK_MUTED))

	_close_button = Button.new()
	_close_button.text = tr("Close")
	_close_button.accessibility_name = tr("Close")
	_close_button.custom_minimum_size = Vector2(0, 48)
	_close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_button.add_theme_font_size_override("font_size", 17)
	_close_button.add_theme_stylebox_override("normal", _box(CLEAR, INK, 2))
	_close_button.add_theme_stylebox_override("hover", _box(CLEAR, INK_MUTED, 2))
	_close_button.add_theme_stylebox_override("pressed", _box(SURFACE_PRESSED, INK, 2))
	_close_button.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3))
	for mode in ["font_color", "font_pressed_color", "font_focus_color"]:
		_close_button.add_theme_color_override(mode, INK)
	_close_button.add_theme_color_override("font_hover_color", INK_MUTED)
	_close_button.pressed.connect(close)
	body.add_child(_close_button)


## Keeps the card at most MAX_WIDTH wide, and inside the side margins on narrow screens.
func _fit() -> void:
	if _scroll == null:
		return
	var width := minf(MAX_WIDTH, size.x - 2.0 * SIDE)
	_scroll.offset_left = -width * 0.5
	_scroll.offset_right = width * 0.5


func _spacer() -> Control:
	var item := Control.new()
	item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func _card_box() -> StyleBoxFlat:
	var box := _box(SURFACE, CLEAR, 0, 18)
	box.set_content_margin_all(18.0)
	box.shadow_size = 10
	box.shadow_color = Color(0, 0, 0, 0.28)
	box.shadow_offset = Vector2(0, 5)
	return box


func _box(fill: Color, border: Color, width: int, radius: int = 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box


func _label(text: String, px: int, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


## One rule step: a drawn mini board on the left, one short line on the right.
func _step_row(step: int, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var art := Control.new()
	art.custom_minimum_size = ILLUSTRATION
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_step.bind(art, step))
	row.add_child(art)
	row.add_child(_label(text, 16))
	return row


## One key row. The row is the accessible item: its name is the sentence itself.
func _key_row(kind: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	var icon := Control.new()
	icon.custom_minimum_size = ICON
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_icon.bind(icon, kind))
	row.add_child(icon)
	row.add_child(_label(text, 16))
	return row


## A square tile with a 1 px edge, as on the board.
func _tile(art: Control, rect: Rect2, fill: Color, edge: Color = TILE_BORDER, width: float = 1.0) -> void:
	art.draw_rect(rect, fill)
	art.draw_rect(rect, edge, false, width)


## A token centred in `center`: a disc (1) or an open ring (0), sized to the tile.
func _token(art: Control, center: Vector2, value: int, radius: float) -> void:
	if value == 1:
		art.draw_circle(center, radius, ACCENT)
	else:
		art.draw_arc(center, radius, 0.0, TAU, 28, BG, maxf(2.0, radius * 0.4), true)


## Step 0: blank, ring and disc in a row joined by arrows. Step 1: a balanced row of
## two rings and two discs. Step 2: two identical rows, the second ringed in red.
func _draw_step(art: Control, step: int) -> void:
	match step:
		0:
			var states := [-1, 0, 1]
			for i in range(3):
				var rect := Rect2(4 + 42 * i, 8, 32, 32)
				_tile(art, rect, SURFACE_ALT)
				if states[i] != -1:
					_token(art, rect.get_center(), states[i], 9.0)
				if i < 2:
					var x0: float = rect.end.x + 2.0
					art.draw_line(Vector2(x0, 24), Vector2(x0 + 6.0, 24), INK_MUTED, 2.0)
		1:
			var row := [1, 0, 0, 1]
			for i in range(4):
				var rect := Rect2(4 + 30 * i, 12, 24, 24)
				_tile(art, rect, SURFACE_ALT)
				_token(art, rect.get_center(), row[i], 6.0)
		2:
			var pattern := [0, 1, 0, 1]
			for i in range(4):
				var top := Rect2(4 + 30 * i, 2, 24, 20)
				_tile(art, top, SURFACE_ALT)
				_token(art, top.get_center(), pattern[i], 5.0)
				var bottom := Rect2(4 + 30 * i, 26, 24, 20)
				_tile(art, bottom, SURFACE_ALT, ERROR, 3.0)
				_token(art, bottom.get_center(), pattern[i], 5.0)


## Key icons: the same tile and token looks as the board.
func _draw_icon(icon: Control, kind: String) -> void:
	var full := Rect2(0, 0, 28, 28)
	match kind:
		"ring":
			_tile(icon, full, SURFACE_ALT)
			_token(icon, full.get_center(), 0, 8.0)
		"disc":
			_tile(icon, full, SURFACE_ALT)
			_token(icon, full.get_center(), 1, 8.0)
		"clue":
			icon.draw_rect(full, GIVEN_TILE)
			icon.draw_rect(full, INK, false, 3.0)
		"conflict":
			_tile(icon, full, SURFACE_ALT, ERROR, 3.0)
		"hint":
			# A board square with the outline it grows to for a moment.
			_tile(icon, Rect2(6, 6, 16, 16), SURFACE_ALT)
			icon.draw_rect(full.grow(-1.0), INK, false, 2.0)
		"chapter":
			icon.draw_circle(Vector2(8, 14), 6.0, INK)
			icon.draw_arc(Vector2(21, 14), 6.0, 0.0, TAU, 28, INK, 2.0, true)
