## One washi piece on the board or in the tray. Draws from a placement, taps to turn, drags to drop.
## Presentation only: the placement is decided by rules.gd, the board decides scale and position.
extends Control

signal grabbed(index: int)
signal released(index: int, centre: Vector2)
signal tapped(index: int)

const Rules = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

## Minimum touch area in points, so small pieces stay easy to hit.
const PAD := 48.0
const DRAG_PX := 12.0

var index := 0
var tone: Color = Color.WHITE
var placement: Dictionary = {}
var unit := 40.0
var turn_offset := 0.0
var ink := 0.0
var locked := false
## True once the figure is finished: the pieces rest and ignore touch.
var frozen := false
var is_selected := false
var hinted := false
var dragging := false
var pressed := false
var press_at := Vector2.ZERO
var grab_offset := Vector2.ZERO


func setup(i: int, color: Color) -> void:
	index = i
	tone = color
	mouse_filter = Control.MOUSE_FILTER_STOP


## Show `p` with its centroid at `centre` (in parent pixels), drawn at `k` pixels per unit.
func show_piece(p: Dictionary, k: float, centre: Vector2, lock: bool) -> void:
	placement = p
	unit = k
	locked = lock
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = describe(p)
	_resize()
	position = centre - size * 0.5
	queue_redraw()


## The translated plain-language name of a piece type, e.g. "Large triangle".
static func type_name(t: String) -> String:
	return I18n.t(str(Rules.PIECE_NAMES.get(t, "Piece")))


## The translated accessibility name of a placed piece, e.g. "Large triangle, turned 90°".
static func describe(p: Dictionary) -> String:
	var text := type_name(str(p["type"]))
	if p["type"] == "PG" and bool(p["flip"]):
		text = I18n.t("%s, flipped") % text
	var turn := (int(p["rot"]) * 45) % 360
	if turn != 0:
		text = I18n.t("%s, turned %d°") % [text, turn]
	return text


func set_unit(k: float) -> void:
	var c := position + size * 0.5
	unit = k
	_resize()
	position = c - size * 0.5
	queue_redraw()


func set_ink(v: float, animate: bool) -> void:
	if not animate:
		ink = v
		queue_redraw()
		return
	var t := create_tween()
	t.tween_method(_set_ink, ink, v, 0.35)


func turn_from(offset: float) -> void:
	turn_offset = offset
	var t := create_tween()
	t.tween_method(_set_turn, offset, 0.0, 0.1)


func _set_ink(v: float) -> void:
	ink = v
	queue_redraw()


func _set_turn(v: float) -> void:
	turn_offset = v
	queue_redraw()


## Vertices centred on the origin (the centroid), in units, before any scale.
func _canon() -> PackedVector2Array:
	var q: Dictionary = placement.duplicate()
	q["x"] = 0.0
	q["y"] = 0.0
	return Rules.vertices(q)


func _resize() -> void:
	var ext_x := 0.0
	var ext_y := 0.0
	for v in _canon():
		ext_x = maxf(ext_x, absf(v.x))
		ext_y = maxf(ext_y, absf(v.y))
	size = Vector2(maxf(ext_x * 2.0 * unit + PAD, PAD), maxf(ext_y * 2.0 * unit + PAD, PAD))


func _gui_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			pressed = true
			dragging = false
			press_at = get_parent().get_local_mouse_position()
		elif pressed:
			pressed = false
			if dragging:
				dragging = false
				queue_redraw()
				released.emit(index, position + size * 0.5)
			elif not locked:
				tapped.emit(index)
		accept_event()
	elif event is InputEventMouseMotion and pressed:
		var here: Vector2 = get_parent().get_local_mouse_position()
		if not dragging and here.distance_to(press_at) > DRAG_PX:
			dragging = true
			grabbed.emit(index)
			grab_offset = here - (position + size * 0.5)
		if dragging:
			position = here - grab_offset - size * 0.5
			queue_redraw()
		accept_event()


func _draw() -> void:
	if placement.is_empty():
		return
	var c := size * 0.5
	var pts := PackedVector2Array()
	for v in _canon():
		pts.append(c + v.rotated(turn_offset) * unit)
	if dragging:
		var shade := PackedVector2Array()
		for p in pts:
			shade.append(p + Vector2(3.0, 6.0))
		draw_colored_polygon(shade, P.SHADOW)
	draw_colored_polygon(pts, tone.lerp(P.NIGHT, ink))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, tone.darkened(0.3).lerp(P.NIGHT, ink), 1.5, true)
	if is_selected:
		draw_polyline(outline, P.GOLD, 3.0, true)
	elif hinted:
		# A dashed ring just outside each edge: the piece that fits the outlined place.
		var ring := PackedVector2Array()
		for p in pts:
			ring.append(p + (p - c).normalized() * 4.0)
		for k in range(ring.size()):
			draw_dashed_line(ring[k], ring[(k + 1) % ring.size()], P.GOLD, 3.0, 6.0)
