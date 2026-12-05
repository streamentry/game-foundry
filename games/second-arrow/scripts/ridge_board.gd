extends Control
## Custom-drawn ridge. Draws the state it is given and reports taps in board
## units (the centre is zero, one unit is the radius of the outer ring). Drags
## that start on the board are consumed here, so they never scroll the page.

signal tapped(board_point: Vector2)

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Palette = preload("res://scripts/palette.gd")

const LABEL_LIMIT: int = 12
## Win reward: a static sage ring round the centre and one ink stone per win tier.
const REWARD_RING_SHARE: float = 0.17
const REWARD_STONE_SHARE: float = 0.5
const REWARD_STONE_RADIUS: float = 6.0
const REWARD_STONE_SPACING: float = 18.0
const REWARD_RING_WIDTH: float = 3.0
## Word rectangles drawn this frame, so overlapping words are skipped.
var _label_rects: Array = []
const UNIT_SHARE: float = 0.42
## A mouse click this soon after a touch is the same tap, emulated by the OS.
const EMULATED_MOUSE_MS: int = 250

var font_px: int = Palette.BODY_PX
## Reduce motion (from settings): arrows are drawn and tapped on straight paths
## from their approach angle. The rules never read this flag.
var reduce_motion: bool = false
## High contrast (from settings): brighter ring, rim, steadiness and arrow colours,
## and a 3 px ink outline around each Second Arrow and the First Arrow. Shapes are
## the same. Off by default; the rules never read this flag.
var high_contrast: bool = false
## Drags that started on the board and were consumed here (tests read this).
var drags_consumed: int = 0
var _state: Dictionary = {}
var _last_touch_ms: int = -100000


func _ready() -> void:
	add_to_group("board")


func set_state(state: Dictionary) -> void:
	_state = state
	queue_redraw()


func to_board(local: Vector2) -> Vector2:
	return (local - size * 0.5) / _unit()


func _unit() -> float:
	return minf(size.x, size.y) * UNIT_SHARE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_consume()
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_last_touch_ms = Time.get_ticks_msec()
			tapped.emit(to_board(touch.position))
		accept_event()
		return
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT:
		if mouse.pressed and Time.get_ticks_msec() - _last_touch_ms > EMULATED_MOUSE_MS:
			tapped.emit(to_board(mouse.position))
		accept_event()


## Board-unit position of an arrow as drawn and tapped. With reduce motion the
## curve and sway are ignored; the radius and approach angle stay the same.
func arrow_point(arrow: Dictionary) -> Vector2:
	if reduce_motion:
		return Vector2.from_angle(float(arrow["base"])) * float(arrow["r"])
	return Rules.arrow_offset(arrow)


## Number of win stones the board shows: the win tier, or 0 when not won.
func reward_stone_count() -> int:
	return Rules.win_tier(_state)


func _consume() -> void:
	drags_consumed += 1
	accept_event()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var unit: float = _unit()
	draw_rect(Rect2(Vector2.ZERO, size), Palette.BACKGROUND)
	for ring in [0.35, 0.65]:
		draw_arc(centre, float(ring) * unit, 0.0, TAU, 96, _pick(Palette.RING, Palette.HC_RING), 2.0)
	draw_arc(centre, Rules.RIM_RADIUS * unit, 0.0, TAU, 128, _pick(Palette.RIM, Palette.HC_RIM), 4.0)
	draw_circle(centre, 0.12 * unit, Palette.POOL)
	if _state.is_empty():
		return
	_draw_steadiness(centre, unit)
	_draw_reward(centre, unit)
	var labels: bool = (_state["arrows"] as Array).size() <= LABEL_LIMIT
	_label_rects = []
	for arrow in _state["arrows"]:
		_draw_second(arrow, centre, unit, labels)
	_draw_incoming(centre, unit)


func _draw_steadiness(centre: Vector2, unit: float) -> void:
	var share: float = clampf(float(_state["steadiness"]) / Rules.STEADINESS_MAX, 0.0, 1.0)
	if share <= 0.0:
		return
	draw_arc(centre, 0.22 * unit, -PI * 0.5, -PI * 0.5 + share * TAU, 96,
		_pick(Palette.STEADY, Palette.HC_STEADY), 8.0)


## Static drawing only: no tween, no timer, and no reduce-motion branch, so the
## board looks the same either way. The tier is the number of stones.
func _draw_reward(centre: Vector2, unit: float) -> void:
	if not Rules.is_won(_state):
		return
	draw_arc(centre, REWARD_RING_SHARE * unit, 0.0, TAU, 96, _pick(Palette.STEADY, Palette.HC_STEADY),
		REWARD_RING_WIDTH)
	var count: int = reward_stone_count()
	for i in range(count):
		var offset: float = (float(i) - float(count - 1) * 0.5) * REWARD_STONE_SPACING
		draw_circle(centre + Vector2(offset, REWARD_STONE_SHARE * unit), REWARD_STONE_RADIUS, Palette.INK)


func _draw_incoming(centre: Vector2, unit: float) -> void:
	if not _state["incoming"]:
		return
	## Drawn inside the ring so it stays on the board at every size.
	var tip: Vector2 = centre + Vector2(0.0, -Rules.RIM_RADIUS * unit * 0.97)
	if high_contrast:
		draw_colored_polygon(_triangle(tip, Palette.HC_OUTLINE_WIDTH), Palette.HC_OUTLINE)
	draw_colored_polygon(_triangle(tip, 0.0), _pick(Palette.FIRST, Palette.HC_FIRST))
	var text: String = "%s  %.1f s" % [
		Rules.first_label(int(_state["incoming_label"])),
		Rules.seconds_until_landing(_state),
	]
	var font: Font = Palette.body_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var label_at: Vector2 = tip + Vector2(-width * 0.5, 40.0)
	draw_rect(Rect2(label_at + Vector2(-8.0, -font_px), Vector2(width + 16.0, font_px * 1.5)),
		Color(Palette.BACKGROUND, 0.9))
	draw_string(Palette.body_font(), tip + Vector2(-180.0, 40.0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 360.0, font_px, Palette.INK)


func _draw_second(arrow: Dictionary, centre: Vector2, unit: float, labels: bool) -> void:
	var position: Vector2 = centre + arrow_point(arrow) * unit
	var label_index: int = int(arrow["label"])
	var grow: float = Palette.HC_OUTLINE_WIDTH
	if Rules.is_hot(arrow):
		_draw_diamond(position, _pick(Palette.HOT, Palette.HC_HOT))
	elif label_index % 2 == 0:
		if high_contrast:
			draw_circle(position, 14.0 + grow, Palette.HC_OUTLINE)
		draw_circle(position, 14.0, _pick(Palette.SECOND, Palette.HC_SECOND))
	else:
		if high_contrast:
			draw_rect(Rect2(position - Vector2(13.0 + grow, 13.0 + grow), Vector2(26.0 + 2.0 * grow, 26.0 + 2.0 * grow)),
				Palette.HC_OUTLINE)
		draw_rect(Rect2(position - Vector2(13.0, 13.0), Vector2(26.0, 26.0)), _pick(Palette.SECOND, Palette.HC_SECOND))
	if labels:
		_draw_second_label(position, Rules.second_label(label_index))


## Draws an arrow's word under it unless it would overlap a word already drawn
## this frame (small boards); the shape alone still marks the arrow.
func _draw_second_label(position: Vector2, text: String) -> void:
	var font: Font = Palette.body_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var rect := Rect2(position + Vector2(-width * 0.5, 40.0 - font_px), Vector2(width, font_px * 1.2))
	for other in _label_rects:
		if rect.intersects(other):
			return
	_label_rects.append(rect)
	draw_string(font, position + Vector2(-110.0, 40.0), text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, font_px, Palette.INK)


func _draw_diamond(position: Vector2, color: Color) -> void:
	if high_contrast:
		draw_colored_polygon(_diamond(position, Palette.HC_OUTLINE_WIDTH), Palette.HC_OUTLINE)
	var points: PackedVector2Array = _diamond(position, 0.0)
	draw_colored_polygon(points, color)
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Palette.INK, 2.0)


## Diamond corners, each pushed out by grow (the diamond's half-diagonal is 18).
func _diamond(position: Vector2, grow: float) -> PackedVector2Array:
	var reach: float = 18.0 + grow
	return PackedVector2Array([
		position + Vector2(0.0, -reach), position + Vector2(reach, 0.0),
		position + Vector2(0.0, reach), position + Vector2(-reach, 0.0),
	])


## First Arrow triangle with its tip at tip, pushed out by grow pixels.
func _triangle(tip: Vector2, grow: float) -> PackedVector2Array:
	return PackedVector2Array([
		tip + Vector2(-16.0 - grow, -20.0 - grow), tip + Vector2(16.0 + grow, -20.0 - grow),
		tip + Vector2(0.0, 4.0 + grow),
	])


## The high-contrast colour when the setting is on, otherwise the default one.
func _pick(normal: Color, contrast: Color) -> Color:
	return contrast if high_contrast else normal
