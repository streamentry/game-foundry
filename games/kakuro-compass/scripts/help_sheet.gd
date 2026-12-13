extends Control
## The "?" help sheet: the rules in three drawn steps, a key for every mark on the
## board, and a "Why?" sentence for the last hint used on this board. It covers the
## play screen while open. Close, or a tap on the dimmed area, hides it and gives
## focus back to the control that had it. Hidden and ignoring input while closed.

signal closed

# Tokens copied from main.gd so the sheet matches the board (see DESIGN.md section 2).
const PAPER := Color("#F2E9D2")
const SURFACE := Color("#FBF6E8")
const SURFACE_ALT := Color("#E6D9B8")
const HAIRLINE := Color("#A7B3BD")
const INK := Color("#0B1A3B")
const INK_MUTED := Color("#4B4F63")
const ACCENT := Color("#C9A24B")
const CLUE := Color("#0E2550")
const CLUE_INK := Color("#E9C974")
const CLUE_EDGE := Color("#2A4A7A")
const SELECTED := Color("#F4DE95")
const PEER := Color("#EDE3C8")
const SUCCESS := Color("#2F6B4A")
const ERROR := Color("#9C2F2A")
const FOCUS := Color("#0B1A3B")
const DIM := Color(0, 0, 0, 0.55)
const CLEAR := Color(0, 0, 0, 0)
const MAX_WIDTH := 386.0
const SIDE := 14.0
const TOP := 24.0
const FADE_TIME := 0.18
const NO_HINT := "No hint used on this board yet."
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
	body.add_child(_step_row(0, tr("Each arrow tile is a sum")))
	body.add_child(_step_row(1, tr("Fill 1–9 in the squares it points at")))
	body.add_child(_step_row(2, tr("No digit twice in one run")))

	body.add_child(_label(tr("Key"), 22))
	body.add_child(_key_row("clue", tr("Clue tile: two sums, down and across.")))
	body.add_child(_key_row("conflict", tr("Conflict mark !: a run under this sum clashes.")))
	body.add_child(_key_row("selected", tr("Selected square: the Compass lists the digits that still fit.")))
	body.add_child(_key_row("finished", tr("Finished run: its digits add up to the sum.")))

	body.add_child(_label(tr("Why?"), 22))
	_why_label = _label(tr(NO_HINT), 16)
	_why_label.name = "WhyLabel"
	body.add_child(_why_label)

	_close_button = Button.new()
	_close_button.text = tr("Close")
	_close_button.accessibility_name = tr("Close")
	_close_button.custom_minimum_size = Vector2(0, 48)
	_close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_button.add_theme_font_size_override("font_size", 17)
	_close_button.add_theme_stylebox_override("normal", _box(CLEAR, INK, 2))
	_close_button.add_theme_stylebox_override("hover", _box(CLEAR, INK_MUTED, 2))
	_close_button.add_theme_stylebox_override("pressed", _box(CLEAR, INK, 2))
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


## Step 0: a clue tile points at three open squares. Step 1: the same run filled with
## 1, 2, 3 under the clue 6. Step 2: a run with a repeated digit, its two equal squares ringed.
func _draw_step(art: Control, step: int) -> void:
	var font: Font = ThemeDB.fallback_font
	var clue_rect := Rect2(4, 8, 32, 32)
	art.draw_rect(clue_rect, CLUE)
	art.draw_rect(clue_rect, CLUE_EDGE, false, 1.0)
	art.draw_string(font, Vector2(10, 31), "6" if step == 1 else ("9" if step == 2 else "3"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CLUE_INK)
	art.draw_line(Vector2(36, 24), Vector2(42, 24), INK_MUTED, 2.0)
	var digits := ["", "", ""]
	if step == 1:
		digits = ["1", "2", "3"]
	elif step == 2:
		digits = ["4", "2", "4"]
	for i in range(3):
		var cell := Rect2(42 + 28 * i, 12, 24, 24)
		var fill := PEER if step == 1 else SURFACE
		art.draw_rect(cell, fill)
		art.draw_rect(cell, HAIRLINE, false, 1.0)
		if digits[i] != "":
			art.draw_string(font, cell.position + Vector2(7, 17), digits[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		if step == 2 and (i == 0 or i == 2):
			art.draw_rect(cell.grow(2.0), ERROR, false, 3.0)


func _draw_icon(icon: Control, kind: String) -> void:
	var font: Font = ThemeDB.fallback_font
	match kind:
		"clue":
			icon.draw_rect(Rect2(0, 0, 28, 28), CLUE)
			icon.draw_rect(Rect2(6, 8, 16, 3), CLUE_INK)
			icon.draw_rect(Rect2(6, 17, 11, 3), CLUE_INK)
		"conflict":
			icon.draw_circle(Vector2(14, 14), 13.0, ERROR)
			icon.draw_string(font, Vector2(10, 20), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SURFACE)
		"selected":
			icon.draw_rect(Rect2(3, 3, 22, 22), SELECTED)
			icon.draw_rect(Rect2(3, 3, 22, 22), INK, false, 3.0)
			icon.draw_rect(Rect2(0, 0, 28, 28), ACCENT, false, 2.0)
		"finished":
			icon.draw_rect(Rect2(1, 7, 26, 14), SURFACE_ALT)
			icon.draw_polyline(PackedVector2Array([Vector2(6, 14), Vector2(12, 20), Vector2(23, 8)]), SUCCESS, 3.0, true)
