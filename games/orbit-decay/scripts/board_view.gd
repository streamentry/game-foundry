extends Control
## Draws the orbit board with _draw(): a planet, three rings and eight sectors.
## Turns a swipe on the board into a move request and a tap into a cell inspection.
signal swipe_requested(dir: String)
signal cell_tapped(index: int)

const CENTER: Vector2 = Vector2(188.0, 188.0)
const PLANET_R: float = 34.0
const RING_INNER: Array = [37.0, 87.0, 137.0]
const RING_OUTER: Array = [85.0, 135.0, 185.0]
const STEP: float = TAU / 8.0
const SWIPE_MIN: float = 40.0
const TAP_MAX: float = 12.0
const SECTORS: int = 8
const CELLS: int = 24
const INK: Color = Color("#0B1020")
const LIGHT: Color = Color("#EEF3FF")
const PLANET: Color = Color("#2E6F95")
const PLANET_EDGE: Color = Color("#7FD8E8")
const EDGE: Color = Color("#3E5285")
const RING_FILL: Array = [Color("#1B2A4D"), Color("#22345E"), Color("#2A3F70")]
const TIER_FILL: Array = [
	Color("#A8C8F0"), Color("#B6E8DC"), Color("#F2E2A0"), Color("#F7B9A2"),
	Color("#F4B0D0"), Color("#C9B0F2"), Color("#A6DDF7"), Color("#FFFFFF"),
]
const DEBRIS_FILL: Color = Color("#3A3F55")
const BROOM_FILL: Color = Color("#F6D365")

var cells: Array = []
var spin_base: Array = [0.0, 0.0, 0.0]
var progress: float = 0.0
var _pressing: bool = false
var _press_pos: Vector2 = Vector2.ZERO


func _init() -> void:
	custom_minimum_size = Vector2(376.0, 376.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in CELLS:
		cells.append(0)


func set_cells(new_cells: Array) -> void:
	cells = new_cells.duplicate()
	queue_redraw()


## Sets the per-ring turn angles (radians) and how far along the turn we are (1 = start, 0 = done).
func set_turn(base: Array, p: float) -> void:
	spin_base = base.duplicate()
	progress = p
	queue_redraw()


func set_progress(p: float) -> void:
	progress = p
	queue_redraw()


func cell_at(point: Vector2) -> int:
	var d: Vector2 = point - CENTER
	var r: float = d.length()
	if r < RING_INNER[0] or r > RING_OUTER[2]:
		return -1
	var ring: int = 0
	while ring < 2 and r > RING_OUTER[ring]:
		ring += 1
	var a: float = fposmod(d.angle() + PI / 2.0 + STEP / 2.0, TAU)
	var sector: int = mini(int(a / STEP), SECTORS - 1)
	return ring * SECTORS + sector


func _draw() -> void:
	draw_circle(CENTER, PLANET_R, PLANET)
	draw_arc(CENTER, PLANET_R, 0.0, TAU, 64, PLANET_EDGE, 2.0)
	for ring in 3:
		for sector in SECTORS:
			_draw_cell(ring, sector)


func _center_angle(sector: int, ring: int) -> float:
	return -PI / 2.0 + float(sector) * STEP + float(spin_base[ring]) * progress


func _draw_cell(ring: int, sector: int) -> void:
	var code: int = int(cells[ring * SECTORS + sector]) if cells.size() == CELLS else 0
	var angle: float = _center_angle(sector, ring)
	var poly: PackedVector2Array = _sector_points(RING_INNER[ring], RING_OUTER[ring], angle)
	var fill: Color = RING_FILL[ring]
	if code >= 1:
		fill = TIER_FILL[code - 1]
	elif code == -1:
		fill = DEBRIS_FILL
	elif code == -2:
		fill = BROOM_FILL
	draw_colored_polygon(poly, fill)
	var mid: float = (float(RING_INNER[ring]) + float(RING_OUTER[ring])) / 2.0
	var pos: Vector2 = CENTER + Vector2(cos(angle), sin(angle)) * mid
	if code >= 1:
		_draw_glyph(code, pos + Vector2(0.0, -6.0))
		draw_string(ThemeDB.fallback_font, Vector2(pos.x - 20.0, pos.y + 20.0),
			str(code), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 16, INK)
	elif code == -1:
		_draw_debris(pos)
	elif code == -2:
		_draw_broom(pos)


func _sector_points(r_in: float, r_out: float, angle: float) -> PackedVector2Array:
	var half: float = STEP / 2.0 - 0.025
	var steps: int = 10
	var pts := PackedVector2Array()
	for k in steps + 1:
		var a: float = angle - half + 2.0 * half * float(k) / float(steps)
		pts.append(CENTER + Vector2(cos(a), sin(a)) * r_out)
	for k in steps + 1:
		var a: float = angle + half - 2.0 * half * float(k) / float(steps)
		pts.append(CENTER + Vector2(cos(a), sin(a)) * r_in)
	return pts


## Tier glyphs: 1 circle, 2 triangle, 3 square, 4 diamond, 5 pentagon, 6 hexagon, 7 ring, 8 star.
func _draw_glyph(tier: int, c: Vector2) -> void:
	match tier:
		1:
			draw_circle(c, 9.0, INK)
		2:
			draw_colored_polygon(_regular(c, 3, 10.0, -PI / 2.0), INK)
		3:
			draw_rect(Rect2(c - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), INK)
		4:
			draw_colored_polygon(_regular(c, 4, 10.0, -PI / 2.0), INK)
		5:
			draw_colored_polygon(_regular(c, 5, 10.0, -PI / 2.0), INK)
		6:
			draw_colored_polygon(_regular(c, 6, 10.0, 0.0), INK)
		7:
			draw_arc(c, 8.0, 0.0, TAU, 24, INK, 3.0)
		_:
			var star := PackedVector2Array()
			for k in 16:
				var r: float = 10.0 if k % 2 == 0 else 4.5
				var a: float = -PI / 2.0 + float(k) * TAU / 16.0
				star.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(star, INK)


func _regular(c: Vector2, sides: int, radius: float, start: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in sides:
		var a: float = start + float(k) * TAU / float(sides)
		pts.append(c + Vector2(cos(a), sin(a)) * radius)
	return pts


func _draw_debris(c: Vector2) -> void:
	draw_line(c + Vector2(-8.0, -8.0), c + Vector2(8.0, 8.0), LIGHT, 3.0)
	draw_line(c + Vector2(-8.0, 8.0), c + Vector2(8.0, -8.0), LIGHT, 3.0)


func _draw_broom(c: Vector2) -> void:
	draw_line(c + Vector2(-12.0, 0.0), c + Vector2(10.0, 0.0), INK, 3.0)
	draw_circle(c + Vector2(12.0, 0.0), 4.0, INK)


func _gui_input(event: InputEvent) -> void:
	var touch: bool = DisplayServer.is_touchscreen_available()
	var pressed: bool = false
	var pos: Vector2 = Vector2.ZERO
	var st := event as InputEventScreenTouch
	var mb := event as InputEventMouseButton
	if st != null and touch:
		pressed = st.pressed
		pos = st.position
	elif mb != null and not touch and mb.button_index == MOUSE_BUTTON_LEFT:
		pressed = mb.pressed
		pos = mb.position
	else:
		return
	accept_event()
	if pressed:
		_pressing = true
		_press_pos = pos
		return
	if not _pressing:
		return
	_pressing = false
	var delta: Vector2 = pos - _press_pos
	if delta.length() >= SWIPE_MIN:
		if absf(delta.x) >= absf(delta.y):
			swipe_requested.emit("right" if delta.x > 0.0 else "left")
		else:
			swipe_requested.emit("down" if delta.y > 0.0 else "up")
	elif delta.length() <= TAP_MAX:
		cell_tapped.emit(cell_at(pos))
