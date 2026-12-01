extends Control
## Draws the garden and reports taps. Holds no game rules.
## Tile shape + a word cue (new, aging, dust) carry the ageing, so colour is never the only cue.

signal cell_pressed(index: int)
## Sent when a tap closes the seam card. That tap places nothing.
signal card_closed

const Rules = preload("res://scripts/dust_rules.gd")
const Palette = preload("res://scripts/palette.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Seam = preload("res://scripts/seam.gd")
const GAP: float = 4.0
const CAPTION_PX: float = 16.0
const CAPTION_MIN_PX: float = 12.0
const SQUARE_MIN: float = 240.0
const CARD_TEXT_MIN_PX: float = 16.0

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
## Strong contrast: full-ink edges, outlined glyphs, larger dust and bold captions.
var strong: bool = false
## The gold seam card drawn over the board when a garden is passed.
var card_visible: bool = false
var card_title: String = ""
var card_line: String = ""
var card_seed: int = 0
var card_elapsed: float = 0.0
var garden_text: String = ""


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
	garden_text = describe(state)
	_refresh_name()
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
	if card_visible:
		hide_card()
		card_closed.emit()
		return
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
		if strong:
			draw_rect(rect, Palette.INK, false, 3.0)
		else:
			draw_rect(rect, Color(Palette.INK, 0.45), false, 2.0)
		_draw_square(rect, square, float(fades[index]))
	if card_visible:
		_draw_card()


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
		if strong:
			draw_arc(centre, radius, 0.0, TAU, 40, Palette.INK, 2.0)
	elif kind == Rules.REED:
		var points := PackedVector2Array([
			centre + Vector2(0.0, -radius),
			centre + Vector2(radius * 0.9, radius * 0.8),
			centre + Vector2(-radius * 0.9, radius * 0.8),
		])
		draw_colored_polygon(points, tint)
		if strong:
			var outline := points.duplicate()
			outline.append(points[0])
			draw_polyline(outline, Palette.INK, 2.0)
	else:
		draw_arc(centre, radius, 0.0, TAU, 40, tint, radius * 0.45)
		if strong:
			var half: float = radius * 0.225 + 1.0
			draw_arc(centre, radius + half, 0.0, TAU, 40, Palette.INK, 1.5)
			draw_arc(centre, maxf(radius - half, 1.0), 0.0, TAU, 40, Palette.INK, 1.5)
	_draw_caption(rect, "aging" if stage == Rules.STAGE_AGING else "new")


func _draw_caption(rect: Rect2, text: String) -> void:
	var font: Font = UiTheme.bold_font() if strong else UiTheme.body_font()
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
	var dot: float = spread * 0.05
	var dot_ink: Color = Color(Palette.INK, 0.7)
	if strong:
		dot *= 1.3
		dot_ink = Color(Palette.INK, 1.0)
	for entry in offsets:
		var offset: Vector2 = entry
		draw_circle(centre + offset * spread, dot, dot_ink)


func _kind_colour(kind: int) -> Color:
	if kind == Rules.STONE:
		return colours["stone"]
	if kind == Rules.REED:
		return colours["reed"]
	return colours["pool"]


## Shows the seam card over the board. The seed fixes the shape of the seam.
func show_card(title: String, line: String, seed_value: int) -> void:
	card_title = title
	card_line = line
	card_seed = seed_value
	card_elapsed = 0.0
	card_visible = true
	_refresh_name()
	queue_redraw()


func hide_card() -> void:
	card_visible = false
	_refresh_name()
	queue_redraw()


## Moves the seam's reveal forward; stops once the seam is fully drawn.
func advance_card(delta: float) -> void:
	if not card_visible or Seam.reveal(card_elapsed, reduce_motion) >= 1.0:
		return
	card_elapsed += delta
	queue_redraw()


func _refresh_name() -> void:
	if card_visible:
		accessibility_name = "%s. %s Tap to continue." % [card_title, card_line]
	else:
		accessibility_name = garden_text


func _draw_card() -> void:
	var card := Rect2(origin(), Vector2(width, height) * cell_size())
	draw_rect(card, Color(Palette.INK, 0.97))
	var drawn: PackedVector2Array = Seam.partial(Seam.points(card_seed), Seam.reveal(card_elapsed, reduce_motion))
	if drawn.size() >= 2:
		var mapped := PackedVector2Array()
		for unit in drawn:
			mapped.append(_card_point(card, unit))
		draw_polyline(mapped, Palette.PAPER, 7.0, true)
		draw_polyline(mapped, Palette.GOLD_BRIGHT, 4.0, true)
	_draw_card_text(card, card_title, 0.62, true, 22.0)
	_draw_card_text(card, card_line, 0.76, false, 18.0)
	_draw_card_text(card, "Tap to continue", 0.90, false, 18.0)


## Unit x spans the card inset by 10% each side; unit y is scaled by the card height around 40%.
func _card_point(card: Rect2, unit: Vector2) -> Vector2:
	var x: float = card.position.x + card.size.x * (0.1 + 0.8 * unit.x)
	var y: float = card.position.y + card.size.y * (0.4 + (unit.y - 0.5))
	return Vector2(x, y)


## One centred line of card text, shrunk to fit the card but never below 16 px.
func _draw_card_text(card: Rect2, text: String, at: float, bold: bool, base_px: float) -> void:
	var font: Font = UiTheme.bold_font() if bold else UiTheme.body_font()
	var px: float = float(roundi(base_px * caption_px / CAPTION_PX))
	var limit: float = card.size.x * 0.9
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x
	if wide > limit:
		px = maxf(CARD_TEXT_MIN_PX, px * limit / wide)
	var baseline := Vector2(card.position.x, card.position.y + card.size.y * at)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, roundi(px), Palette.PAPER)
