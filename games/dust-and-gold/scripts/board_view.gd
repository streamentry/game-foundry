extends Control
## Draws the garden and reports taps. Holds no game rules.
## Tile shape + a word cue (new, aging, dust) carry the ageing, so colour is never the only cue.

signal cell_pressed(index: int)

const Rules = preload("res://scripts/dust_rules.gd")
const Palette = preload("res://scripts/palette.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const GAP: float = 4.0
const CAPTION_PX: float = 16.0
const CAPTION_MIN_PX: float = 12.0
const SQUARE_MIN: float = 240.0

var cells: Array = []
var fades: Array = []
var colours: Dictionary = {}
var width: int = 6
var height: int = 6
var prime: int = 3
var caption_px: float = CAPTION_PX
## Mirrors the Reduce motion setting. The board draws no pulses or wobble; fading is
## handled by the page, which jumps straight to target when this is on.
var reduce_motion: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("board")
	custom_minimum_size = Vector2(SQUARE_MIN, SQUARE_MIN)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func set_garden(state: Dictionary, next_fades: Array, next_colours: Dictionary, text_scale: float) -> void:
	cells = state["cells"]
	width = int(state["w"])
	height = int(state["h"])
	prime = Rules.prime_age(state)
	fades = next_fades
	colours = next_colours
	caption_px = CAPTION_PX * text_scale
	accessibility_name = describe(state)
	queue_redraw()


func describe(state: Dictionary) -> String:
	var tiles: int = Rules.tile_count(state)
	var dust: int = Rules.dust_count(state)
	var open: int = Rules.open_count(state)
	return "Garden board: %d tiles, %d dust, %d open squares. Tap an open square to place the selected tile." % [tiles, dust, open]


func side() -> float:
	return minf(size.x, size.y)


func cell_size() -> float:
	return side() / float(maxi(width, height))


func origin() -> Vector2:
	var grid: Vector2 = Vector2(width, height) * cell_size()
	return (size - grid) * 0.5


func cell_at(point: Vector2) -> int:
	var cell: float = cell_size()
	if cell <= 0.0 or cells.is_empty():
		return -1
	var local: Vector2 = point - origin()
	var col: int = floori(local.x / cell)
	var row: int = floori(local.y / cell)
	if col < 0 or col >= width or row < 0 or row >= height:
		return -1
	return row * width + col


func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		accept_event()
		if touch.pressed:
			_press(touch.position)
		return
	if event is InputEventScreenDrag:
		accept_event()
		return
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return
	# Touch screens also send emulated mouse events; the touch event above already counted.
	if press.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	accept_event()
	_press(press.position)


func _press(point: Vector2) -> void:
	var index: int = cell_at(point)
	if index >= 0:
		cell_pressed.emit(index)


func _draw() -> void:
	if cells.size() != width * height or fades.size() != cells.size() or colours.is_empty():
		return
	var cell: float = cell_size()
	var start: Vector2 = origin()
	var inset: Vector2 = Vector2(GAP, GAP)
	for index in range(cells.size()):
		var square: Dictionary = cells[index]
		if int(square["kind"]) == Rules.VOID:
			continue
		var col: int = index % width
		var row: int = floori(float(index) / float(width))
		var rect := Rect2(start + Vector2(col, row) * cell + inset, Vector2(cell, cell) - inset * 2.0)
		draw_rect(rect, colours["plot"])
		draw_rect(rect, Color(Palette.INK, 0.45), false, 2.0)
		_draw_square(rect, square, float(fades[index]))


func _draw_square(rect: Rect2, square: Dictionary, fade: float) -> void:
	var stage: int = Rules.stage_of(square, prime)
	if stage == Rules.STAGE_NONE:
		return
	if stage == Rules.STAGE_DUST:
		_draw_dust(rect)
		_draw_caption(rect, "dust")
		return
	var kind: int = int(square["kind"])
	var centre: Vector2 = _glyph_centre(rect)
	var radius: float = minf(rect.size.x, rect.size.y) * (0.16 - 0.04 * fade)
	var tint: Color = _kind_colour(kind).lerp(colours["dust"], fade)
	if stage == Rules.STAGE_AGING:
		draw_arc(centre, radius * 1.3, 0.0, TAU, 40, Palette.INK, 2.0)
	if kind == Rules.STONE:
		draw_circle(centre, radius, tint)
	elif kind == Rules.REED:
		var points := PackedVector2Array([
			centre + Vector2(0.0, -radius),
			centre + Vector2(radius * 0.9, radius * 0.8),
			centre + Vector2(-radius * 0.9, radius * 0.8),
		])
		draw_colored_polygon(points, tint)
	else:
		draw_arc(centre, radius, 0.0, TAU, 40, tint, radius * 0.45)
	_draw_caption(rect, "aging" if stage == Rules.STAGE_AGING else "new")


func _draw_caption(rect: Rect2, text: String) -> void:
	var font: Font = UiTheme.body_font()
	var limit: float = rect.size.x * 0.9
	var px: float = caption_px
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x
	if wide > limit:
		px = maxf(CAPTION_MIN_PX, px * limit / wide)
	var baseline := Vector2(rect.position.x, rect.end.y - rect.size.y * 0.08)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, roundi(px), Palette.INK)


## The glyph sits in the upper part of the square; the word sits in its own band below.
func _glyph_centre(rect: Rect2) -> Vector2:
	return rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.36)


func _draw_dust(rect: Rect2) -> void:
	var centre: Vector2 = _glyph_centre(rect)
	var spread: float = minf(rect.size.x, rect.size.y) * 0.8
	var offsets: Array = [
		Vector2(-0.3, -0.25), Vector2(0.05, -0.35), Vector2(0.3, 0.0),
		Vector2(-0.12, 0.18), Vector2(0.2, 0.3),
	]
	for entry in offsets:
		var offset: Vector2 = entry
		draw_circle(centre + offset * spread, spread * 0.05, Color(Palette.INK, 0.7))


func _kind_colour(kind: int) -> Color:
	if kind == Rules.STONE:
		return colours["stone"]
	if kind == Rules.REED:
		return colours["reed"]
	return colours["pool"]
