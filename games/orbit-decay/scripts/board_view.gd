extends Control
## Draws the orbit board with _draw(): a planet, three rings and eight sectors.
## Every cell also has an invisible child Control that carries its accessible name.
## Turns a swipe on the board into a move request and a tap into a cell inspection.
## A press that starts on the board is consumed, so the page never scrolls from a board gesture.
signal swipe_requested(dir: String)
signal cell_tapped(index: int)

const Rules = preload("res://scripts/rules.gd")
## Geometry is drawn in a 376-point design space and shown at BOARD_SIDE points, so the board fits
## beside a scrollbar on a 375-point phone at 150% text. Tile numbers are drawn at 17 to show as 16.
const BOARD_SIDE: float = 360.0
const DESIGN_SIDE: float = 376.0
const SHOW: float = BOARD_SIDE / DESIGN_SIDE
const CENTER: Vector2 = Vector2(188.0, 188.0)
const PLANET_R: float = 34.0
const RING_INNER: Array = [37.0, 87.0, 137.0]
const RING_OUTER: Array = [85.0, 135.0, 185.0]
const RING_NAMES: Array = ["low", "middle", "high"]
const STEP: float = TAU / 8.0
const SWIPE_MIN: float = 40.0
const SWIPE_LENGTH: float = 140.0
const TAP_MAX: float = 12.0
const SECTORS: int = 8
const CELLS: int = 24
const INK: Color = Color("#0B1020")
const LIGHT: Color = Color("#EEF3FF")
const PLANET: Color = Color("#2E6F95")
const PLANET_EDGE: Color = Color("#7FD8E8")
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
var _cell_nodes: Array = []
## The cell outlined by the first-of-tier mark, and its strength (1 = full, 0 = none).
var mark_index: int = -1
var mark_strength: float = 0.0
## High contrast: empty cells go near-black, every cell gets a light outline and the planet rim is thicker.
var high_contrast: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(BOARD_SIDE, BOARD_SIDE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = "Orbit board: three rings of eight sectors"
	for i in CELLS:
		cells.append(0)


func _ready() -> void:
	for i in CELLS:
		var node := Control.new()
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
		_cell_nodes.append(node)
	_sync_cell_nodes()


func set_cells(new_cells: Array) -> void:
	cells = new_cells.duplicate()
	queue_redraw()
	_sync_cell_nodes()


## Sets the per-ring turn angles (radians) and how far along the turn we are (1 = start, 0 = done).
func set_turn(base: Array, p: float) -> void:
	spin_base = base.duplicate()
	progress = p
	queue_redraw()
	_sync_cell_nodes()


func set_progress(p: float) -> void:
	progress = p
	queue_redraw()
	_sync_cell_nodes()


## Outlines one cell with the accent colour at the given strength. Index -1 or strength 0 clears it.
func set_mark(index: int, strength: float) -> void:
	mark_index = index
	mark_strength = strength
	queue_redraw()


func set_high_contrast(on: bool) -> void:
	high_contrast = on
	queue_redraw()


func cell_at(point: Vector2) -> int:
	var d: Vector2 = point / SHOW - CENTER
	var r: float = d.length()
	if r < RING_INNER[0] or r > RING_OUTER[2]:
		return -1
	var ring: int = 0
	while ring < 2 and r > RING_OUTER[ring]:
		ring += 1
	var a: float = fposmod(d.angle() + PI / 2.0 + STEP / 2.0, TAU)
	var sector: int = mini(int(a / STEP), SECTORS - 1)
	return ring * SECTORS + sector


## Accessible name for one cell, e.g. "Ring 2 (high), sector 5: Station, tier 5".
static func describe_cell(index: int, code: int) -> String:
	var ring: int = index / SECTORS
	var where: String = "Ring %d (%s), sector %d" % [ring, RING_NAMES[ring], index % SECTORS + 1]
	if code >= 1:
		return "%s: %s, tier %d" % [where, Rules.tier_name(code), code]
	if code == Rules.DEBRIS:
		return where + ": Debris"
	if code == Rules.BROOM:
		return where + ": Laser Broom"
	return where + ": empty"


## Swipe gesture for a move direction, in board-local points.
static func swipe_vector(dir: String) -> Vector2:
	match dir:
		"left":
			return Vector2(-SWIPE_LENGTH, 0.0)
		"right":
			return Vector2(SWIPE_LENGTH, 0.0)
		"up":
			return Vector2(0.0, -SWIPE_LENGTH)
	return Vector2(0.0, SWIPE_LENGTH)


## One press, evenly spaced drags, and a release: the events of a swipe (window coordinates).
static func swipe_events(start: Vector2, delta: Vector2, steps: int) -> Array:
	var out: Array = []
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.position = start
	press.pressed = true
	out.append(press)
	for k in range(1, steps + 1):
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = start + delta * float(k) / float(steps)
		drag.relative = delta / float(steps)
		out.append(drag)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.position = start + delta
	release.pressed = false
	out.append(release)
	return out


func cell_code(index: int) -> int:
	return int(cells[index]) if cells.size() == CELLS else 0


## The cell's outline as a polygon in board-local points, at the current turn angle.
func cell_points(index: int) -> PackedVector2Array:
	var ring: int = index / SECTORS
	var sector: int = index % SECTORS
	return _sector_points(RING_INNER[ring], RING_OUTER[ring], _center_angle(sector, ring))


func _sync_cell_nodes() -> void:
	if _cell_nodes.size() != CELLS:
		return
	for i in CELLS:
		var box := Rect2(cell_points(i)[0] * SHOW, Vector2.ZERO)
		for p in cell_points(i):
			box = box.expand(p * SHOW)
		var node: Control = _cell_nodes[i]
		node.position = box.position
		node.size = box.size
		node.accessibility_name = describe_cell(i, cell_code(i))


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(SHOW, SHOW))
	draw_circle(CENTER, PLANET_R, PLANET)
	if high_contrast:
		draw_arc(CENTER, PLANET_R, 0.0, TAU, 64, LIGHT, 3.0)
	else:
		draw_arc(CENTER, PLANET_R, 0.0, TAU, 64, PLANET_EDGE, 2.0)
	for ring in 3:
		for sector in SECTORS:
			_draw_cell(ring, sector)
	if mark_index >= 0 and mark_strength > 0.0:
		var outline: PackedVector2Array = cell_points(mark_index)
		outline.append(outline[0])
		var mark_color: Color = Color("#7FD8E8")
		mark_color.a = mark_strength
		draw_polyline(outline, mark_color, 3.0)


func _center_angle(sector: int, ring: int) -> float:
	return -PI / 2.0 + float(sector) * STEP + float(spin_base[ring]) * progress


func _draw_cell(ring: int, sector: int) -> void:
	var index: int = ring * SECTORS + sector
	var code: int = cell_code(index)
	var angle: float = _center_angle(sector, ring)
	var poly: PackedVector2Array = _sector_points(RING_INNER[ring], RING_OUTER[ring], angle)
	var fill: Color = RING_FILL[ring]
	if code == 0 and high_contrast:
		fill = Color("#0B1020")
	elif code >= 1:
		fill = TIER_FILL[code - 1]
	elif code == Rules.DEBRIS:
		fill = DEBRIS_FILL
	elif code == Rules.BROOM:
		fill = BROOM_FILL
	draw_colored_polygon(poly, fill)
	if high_contrast:
		var outline: PackedVector2Array = poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, LIGHT, 2.0)
	var mid: float = (float(RING_INNER[ring]) + float(RING_OUTER[ring])) / 2.0
	var pos: Vector2 = CENTER + Vector2(cos(angle), sin(angle)) * mid
	if code >= 1:
		_draw_glyph(code, pos + Vector2(0.0, -6.0))
		draw_string(ThemeDB.fallback_font, Vector2(pos.x - 20.0, pos.y + 20.0),
			str(code), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 17, INK)
	elif code == Rules.DEBRIS:
		_draw_debris(pos)
	elif code == Rules.BROOM:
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


## Board input. Touch presses always count; mouse counts only on machines without a touch screen,
## so an emulated mouse event never doubles a touch swipe. Once a press starts here, its drags and
## release are consumed, so the enclosing ScrollContainer never scrolls from a board gesture.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_pointer(st.pressed, st.position)
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_pointer(mb.pressed, mb.position)
	elif not (_pressing and (event is InputEventScreenDrag or event is InputEventMouseMotion)):
		return
	get_viewport().set_input_as_handled()


func _pointer(pressed: bool, pos: Vector2) -> void:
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
