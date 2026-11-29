extends Control
## Draws the 5x5 city and its Giants, and turns swipes into moves.
## Giants are drawn as one 2x2 panel spanning their cells, with name, number and label.

signal swipe(dir: String)

const Codes = preload("res://scripts/codes.gd")
const Palette = preload("res://scripts/palette.gd")

const GAP: float = 4.0
const SWIPE_MIN: float = 40.0
const NAME_PX: int = 16
const TIER_PX: int = 22
const GIANT_NUMBER_PX: int = 40

var state: Dictionary = {}
var _press_at: Vector2 = Vector2.ZERO
var _pressed: bool = false


func show_state(st: Dictionary) -> void:
	state = st
	queue_redraw()


func cell_side() -> float:
	return (minf(size.x, size.y) - GAP * float(Codes.SIZE - 1)) / float(Codes.SIZE)


func cell_rect(r: int, c: int) -> Rect2:
	var s: float = cell_side()
	return Rect2(float(c) * (s + GAP), float(r) * (s + GAP), s, s)


## Short fade-in after a changing move. The UI skips it under Reduce motion.
func pulse() -> void:
	modulate = Color(0.9, 0.9, 0.9, 1.0)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.12)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.FRAME)
	if state.is_empty():
		return
	var font: Font = get_theme_default_font()
	var cells: Array = state["cells"]
	for r in range(Codes.SIZE):
		for c in range(Codes.SIZE):
			_draw_cell(font, r, c, int(cells[r * Codes.SIZE + c]))
	for g: Dictionary in state["giants"]:
		_draw_giant(font, g)


func _draw_cell(font: Font, r: int, c: int, code: int) -> void:
	var rect: Rect2 = cell_rect(r, c)
	if code == Codes.EMPTY:
		_box(rect, Palette.CELL)
		return
	_box(rect, Palette.fill_for(code))
	var ink: Color = Palette.ink_for(code)
	var y: float = rect.position.y + 5.0
	for line in Codes.label_lines(code):
		_text(font, rect.position.x, rect.size.x, y, String(line), NAME_PX, ink)
		y += font.get_height(NAME_PX)
	var glyph: String = String(Codes.GLYPHS[code])
	if Codes.is_building(code):
		glyph += " " + str(code)
	var tier_top: float = rect.end.y - 5.0 - font.get_height(TIER_PX)
	_text(font, rect.position.x, rect.size.x, tier_top, glyph, TIER_PX, ink)


func _draw_giant(font: Font, g: Dictionary) -> void:
	var first: Rect2 = cell_rect(int(g["r"]), int(g["c"]))
	var last: Rect2 = cell_rect(int(g["r"]) + 1, int(g["c"]) + 1)
	var rect: Rect2 = Rect2(first.position, last.end - first.position).grow(-2.0)
	var wild: bool = bool(g["wild"])
	var fill: Color = Palette.WILD_GIANT if wild else Palette.YOUR_GIANT
	_box(rect, fill, Palette.INK, 3)
	var title: String = "Wild Giant" if wild else "Your Giant"
	_text(font, rect.position.x, rect.size.x, rect.position.y + 8.0, title, NAME_PX, Palette.PAPER)
	_text(font, rect.position.x, rect.size.x, rect.position.y + rect.size.y * 0.36,
		str(int(g["power"])), GIANT_NUMBER_PX, Palette.PAPER)
	_text(font, rect.position.x, rect.size.x, rect.end.y - 8.0 - font.get_height(NAME_PX),
		"power", NAME_PX, Palette.PAPER)


func _box(rect: Rect2, color: Color, border: Color = Color.TRANSPARENT, width: int = 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(10)
	if width > 0:
		box.border_color = border
		box.set_border_width_all(width)
	draw_style_box(box, rect)


func _text(font: Font, x: float, width: float, top: float, text: String, px: int, color: Color) -> void:
	draw_string(font, Vector2(x, top + font.get_ascent(px)), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, px, color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_press_or_release((event as InputEventScreenTouch).pressed, (event as InputEventScreenTouch).position)
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		# Ignore mouse events emulated from touch; the ScreenTouch branch covers them.
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.device != InputEvent.DEVICE_ID_EMULATION:
			_press_or_release(mouse.pressed, mouse.position)


func _press_or_release(pressed: bool, at: Vector2) -> void:
	if pressed:
		_press_at = at
		_pressed = true
	elif _pressed:
		_pressed = false
		var delta: Vector2 = at - _press_at
		if maxf(absf(delta.x), absf(delta.y)) >= SWIPE_MIN:
			if absf(delta.x) > absf(delta.y):
				swipe.emit("right" if delta.x > 0.0 else "left")
			else:
				swipe.emit("down" if delta.y > 0.0 else "up")
	accept_event()
