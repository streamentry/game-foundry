extends Control
## The "?" help sheet: the rules in three drawn steps, a key for every mark on the
## board, and a "Why?" sentence for the last hint. It covers the play screen while
## open. Close or a tap outside the card closes it and gives focus back to the
## control that had it. Hidden and ignoring input while closed.

signal closed

const SURFACE := Color("#FFFBF2")
const SOFT := Color("#EAE1CB")
const INK := Color("#27343D")
const INK_MUTED := Color("#5B6670")
const ACCENT := Color("#C4452F")
const SUCCESS := Color("#2F6B5A")
const FOCUS := Color("#2B5F8C")
const DIM := Color(0, 0, 0, 0.45)
const CLEAR := Color(0, 0, 0, 0)
const MAX_WIDTH := 386.0
const SIDE := 14.0
const TOP := 24.0
const FADE_TIME := 0.18
const NO_HINT := "No hint used on this board yet."
const ILLUSTRATION := Vector2(96, 40)
const ICON := Vector2(24, 24)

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


## Shows the sheet. `why_text` is the last hint's sentence ("" for none yet).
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

	body.add_child(_label("How to play", 22))
	body.add_child(_step_row(0, "Tap a square to fill it."))
	body.add_child(_step_row(1, "Tap it again to cross it out as empty."))
	body.add_child(_step_row(2, "Each number is a block of filled squares, in order, with a gap between blocks."))

	body.add_child(_label("Key", 22))
	body.add_child(_key_row("filled", "A filled square, part of the picture."))
	body.add_child(_key_row("crossed", "A crossed square, marked empty."))
	body.add_child(_key_row("unknown", "A square you have not decided yet."))
	body.add_child(_key_row("done", "A clue line that matches, done."))
	body.add_child(_key_row("current", "The clues for the square you just tapped."))

	body.add_child(_label("Why?", 22))
	_why_label = _label(tr(NO_HINT), 16)
	_why_label.name = "WhyLabel"
	body.add_child(_why_label)

	body.add_child(_label("Every board has one answer, found by logic alone. No timer, no account.", 16, INK_MUTED))

	_close_button = Button.new()
	_close_button.text = "Close"
	_close_button.accessibility_name = tr("Close")
	_close_button.custom_minimum_size = Vector2(0, 48)
	_close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_button.add_theme_font_size_override("font_size", 17)
	_close_button.add_theme_stylebox_override("normal", _box(CLEAR, INK, 2))
	_close_button.add_theme_stylebox_override("hover", _box(SOFT, INK, 2))
	_close_button.add_theme_stylebox_override("pressed", _box(CLEAR, INK, 2))
	_close_button.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3))
	for mode in ["font_color", "font_pressed_color", "font_focus_color"]:
		_close_button.add_theme_color_override(mode, INK)
	_close_button.add_theme_color_override("font_hover_color", INK)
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


## Three mini squares in a row. Step 0 fills the middle square, step 1 crosses it,
## step 2 shows a block of two filled squares and an empty one after it.
func _draw_step(art: Control, step: int) -> void:
	var rects: Array[Rect2] = [Rect2(8, 8, 24, 24), Rect2(36, 8, 24, 24), Rect2(64, 8, 24, 24)]
	art.draw_rect(Rect2(4, 4, 88, 32), SOFT)   # the board tray
	for rect in rects:
		art.draw_rect(rect, SURFACE)
		art.draw_rect(rect, INK_MUTED, false, 1.0)
	if step == 0:
		art.draw_rect(rects[1], ACCENT)
		art.draw_rect(rects[1].grow(3.0), FOCUS, false, 3.0)
	elif step == 1:
		_cross(art, rects[1], INK)
		art.draw_rect(rects[1].grow(3.0), FOCUS, false, 3.0)
	else:
		art.draw_rect(rects[0], ACCENT)
		art.draw_rect(rects[1], ACCENT)
		_cross(art, rects[2], INK)


func _cross(art: Control, rect: Rect2, color: Color) -> void:
	var r := rect.grow(-6.0)
	art.draw_line(r.position, r.end, color, 2.5, true)
	art.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), color, 2.5, true)


func _draw_icon(icon: Control, kind: String) -> void:
	var cell := Rect2(2, 2, 20, 20)
	match kind:
		"filled":
			icon.draw_rect(cell, ACCENT)
		"crossed":
			icon.draw_rect(cell, SURFACE)
			icon.draw_rect(cell, INK_MUTED, false, 1.0)
			_cross(icon, cell, INK)
		"unknown":
			icon.draw_rect(cell, SURFACE)
			icon.draw_rect(cell, INK_MUTED, false, 1.0)
			icon.draw_circle(Vector2(12, 12), 2.0, INK)
		"done":
			icon.draw_rect(cell, SURFACE)
			icon.draw_rect(cell, INK_MUTED, false, 1.0)
			icon.draw_rect(Rect2(19, 2, 3, 20), SUCCESS)
		"current":
			icon.draw_rect(cell, SOFT)
			icon.draw_rect(cell, FOCUS, false, 2.5)
