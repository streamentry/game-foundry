extends RefCounted
## Builds the game's controls so that every screen dresses them the same way: ivory keys for
## the main action, lapis for a choice, quiet outlines for the rest, gold for focus.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Art = preload("res://scripts/art.gd")
const Display = preload("res://scripts/kit/display.gd")

const TOUCH := 48.0


static func text(parent: Node, value: String, size: int = 18, colour: Color = P.SHELL, bold: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Look.label(parent, value, P.bold_font() if bold else P.text_font(), size, colour, align, true)
	l.add_theme_constant_override("line_spacing", 1)
	return l


static func title(parent: Node, value: String, size: int = 24, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Look.label(parent, value, P.title_font(), size, P.SHELL, align, true)


## Gives `c` the largest size, from `base` down to `least`, at which `said` fits `room` wide:
## the whole line, or with `by_word` only its longest word, as the rest may wrap. Translations
## differ a great deal in length. Larger text scales the result as usual. Returns the width of
## what had to fit.
static func fit_text(c: Control, said: String, base: int, least: int, room: float, by_word: bool = false) -> float:
	var grow := Display.LARGE_SCALE if Display.large_text else 1.0
	var font := c.get_theme_font("font")
	var pieces := said.split(" ", false) if by_word else PackedStringArray([said])
	var px := base
	var need := 0.0
	while true:
		need = 0.0
		for piece in pieces:
			need = maxf(need, font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * grow)).x)
		if need <= room or px <= least:
			break
		px -= 1
	c.set_meta(&"_display_px", px)
	c.add_theme_font_size_override("font_size", roundi(px * grow))
	return need


## A row that wraps onto more lines when a language needs more room than one line has. Its
## buttons keep their words whole.
static func flow(parent: Node, separation: int = 8) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", separation)
	f.add_theme_constant_override("v_separation", separation)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(f)
	return f


static func gap(parent: Node, height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## kind: "primary" (the ivory key), "lapis", "plain".
static func button(parent: Node, value: String, kind: String = "plain", size: int = 18) -> Button:
	var b := Button.new()
	b.text = value
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(TOUCH, TOUCH)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dress(b, kind, size)
	if parent != null:
		parent.add_child(b)
	return b


static func dress(b: BaseButton, kind: String, size: int = 18) -> void:
	var fill := P.PANEL
	var edge := P.PANEL_EDGE
	var ink := P.SHELL
	var lip := 3
	match kind:
		"primary":
			fill = P.IVORY
			edge = P.IVORY_EDGE
			ink = P.INK
			lip = 4
		"lapis":
			fill = P.LAPIS
			edge = Color("#8FA6DA")
	var normal := _key(fill, edge, lip)
	var hover := _key(fill.lightened(0.05), edge, lip)
	var pressed := _key(fill.darkened(0.10), edge, 1)
	var disabled := _key(P.SHEET, P.PANEL_EDGE, 1)
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled,
		"focus": Look.focus_ring(P.GOLD, 12), "ink": ink, "ink_disabled": P.SHELL_SOFT},
		P.bold_font(), size)


static func _key(fill: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var s := Look.key(fill, 12, edge, lip)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6 + lip - 1
	return s


## One of a set of choices. The chosen one has a gold frame and a drawn check mark, so the
## state is never told by colour alone.
static func choice(parent: Node, value: String, on: bool, size: int = 18) -> Button:
	var b := Button.new()
	b.text = value
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(TOUCH, TOUCH)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var off := _choice_box(P.PANEL, P.PANEL_EDGE, 1)
	var sel := _choice_box(P.LAPIS, P.GOLD, 3)
	Look.dress(b, {"normal": off, "hover": off, "pressed": sel, "focus": Look.focus_ring(P.SHELL, 12), "ink": P.SHELL}, P.bold_font(), size)
	b.add_theme_stylebox_override("hover_pressed", sel)
	b.draw.connect(func() -> void:
		if b.button_pressed:
			var c := Vector2(b.size.x - 11.0, 9.0)
			b.draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-2, 4), c + Vector2(5, -4)]), P.GOLD, 2.5, true))
	parent.add_child(b)
	return b


static func _choice_box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var s := Look.box(fill, 12, edge, width)
	s.content_margin_left = 14
	s.content_margin_right = 18
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## A pill switch with its label, full width.
static func switch(parent: Node, value: String, on: bool, size: int = 18) -> CheckButton:
	var c := CheckButton.new()
	c.text = value
	c.set_pressed_no_signal(on)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.custom_minimum_size = Vector2(TOUCH, TOUCH)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_font_override("font", P.text_font())
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", P.SHELL)
	var box := Look.box(P.PANEL, 12, P.PANEL_EDGE, 1)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		c.add_theme_stylebox_override(state, box)
	c.add_theme_stylebox_override("focus", Look.focus_ring(P.GOLD, 12))
	Look.dress_switch(c, Color("#3E74D8"), Color("#565C74"), P.SHELL)
	# Read right to left, a switch that is on has its knob on the left.
	for state in ["checked", "unchecked"]:
		var image := c.get_theme_icon(state).get_image()
		image.flip_x()
		c.add_theme_icon_override(state + "_mirrored", ImageTexture.create_from_image(image))
	parent.add_child(c)
	return c


## A round or square button that shows only a drawn glyph: "home" or "close".
static func glyph_button(parent: Node, glyph: String, name_said: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(TOUCH, TOUCH)
	b.accessibility_name = name_said
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var radius := 24 if glyph == "close" else 14
	var normal := Look.box(P.PANEL, radius, P.PANEL_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
	var pressed := Look.box(P.PANEL.darkened(0.15), radius, P.PANEL_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": pressed, "focus": Look.focus_ring(P.GOLD, radius)})
	b.draw.connect(func() -> void:
		var c := b.size / 2.0
		if glyph == "close":
			b.draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), P.SHELL, 3.0, true)
			b.draw_line(c + Vector2(8, -8), c + Vector2(-8, 8), P.SHELL, 3.0, true)
		else:
			b.draw_polyline(PackedVector2Array([c + Vector2(-11, -1), c + Vector2(0, -11), c + Vector2(11, -1)]), P.SHELL, 2.8, true)
			b.draw_polyline(PackedVector2Array([c + Vector2(-8, -2), c + Vector2(-8, 10), c + Vector2(8, 10), c + Vector2(8, -2)]), P.SHELL, 2.8, true)
			b.draw_rect(Rect2(c + Vector2(-2.5, 2), Vector2(5, 8)), P.SHELL))
	parent.add_child(b)
	return b


## A small drawing of the given size, painted by `paint(control)`.
static func picture(parent: Node, size: Vector2, paint: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func() -> void: paint.call(c))
	parent.add_child(c)
	return c


## A raised panel holding a column.
static func card(parent: Node, separation: int = 6) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.PANEL, 14, P.PANEL_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 10, 12, 10)))
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", separation)
	panel.add_child(col)
	return col


static func row(parent: Node, separation: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	return h


static func column(parent: Node, separation: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v
