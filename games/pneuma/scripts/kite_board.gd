extends Control
## Draws the kite, gates, breath guide and turbulence bar from a flight state.
## Drawing only: every rule lives in breath_rules.gd.

const Rules = preload("res://scripts/breath_rules.gd")
const PAPER: Color = Color("#f4efe3")
const INK: Color = Color("#1f2a2e")
const TEAL: Color = Color("#2f6f73")
const KRAFT: Color = Color("#c9b98f")
const RUST: Color = Color("#a8432a")
const MIST: Color = Color("#d5e3e0")
const WINDOW_UNITS: float = 200.0
const KITE_X_SHARE: float = 0.3
const BAR_HEIGHT: float = 14.0
const BAR_MARGIN: float = 12.0

var flight: Dictionary = {}
var guide_level: float = 0.0


func show_flight(state: Dictionary, guide: float) -> void:
	flight = state
	guide_level = guide
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(Vector2.ZERO, size), INK, false, 2.0)
	if flight.is_empty():
		return
	_draw_gates()
	_draw_kite()
	_draw_guide()
	_draw_turbulence()


func _playfield_height() -> float:
	return size.y - BAR_HEIGHT - BAR_MARGIN * 2.0


func _screen_x(world_x: float) -> float:
	return size.x * KITE_X_SHARE + (world_x - float(flight["x"])) * size.x / WINDOW_UNITS


func _screen_y(world_y: float) -> float:
	return (1.0 - world_y / Rules.CEILING) * _playfield_height() + BAR_MARGIN


func _draw_gates() -> void:
	var gates: Array = flight["course"]["gates"]
	var next_index: int = Rules.passed_gates(flight)
	for i in range(gates.size()):
		var gate: Dictionary = gates[i]
		var sx: float = _screen_x(float(gate["x"]))
		if sx < -24.0 or sx > size.x + 24.0:
			continue
		var top: float = _screen_y(float(gate["cy"]) + float(gate["h"]) * 0.5)
		var bottom: float = _screen_y(float(gate["cy"]) - float(gate["h"]) * 0.5)
		var ground: float = _screen_y(0.0)
		draw_rect(Rect2(sx - 8.0, 0.0, 16.0, top), KRAFT)
		draw_rect(Rect2(sx - 8.0, bottom, 16.0, ground - bottom), KRAFT)
		var width: float = 4.0 if i == next_index else 2.0
		draw_line(Vector2(sx - 8.0, top), Vector2(sx + 8.0, top), INK, width)
		draw_line(Vector2(sx - 8.0, bottom), Vector2(sx + 8.0, bottom), INK, width)
		if i < Rules.passed_gates(flight):
			var mid: float = (top + bottom) * 0.5
			draw_polyline(PackedVector2Array([Vector2(sx - 6, mid), Vector2(sx - 1, mid + 5),
				Vector2(sx + 7, mid - 6)]), TEAL, 3.0)


func _draw_kite() -> void:
	var kx: float = size.x * KITE_X_SHARE
	var ky: float = _screen_y(float(flight["y"]))
	var body := PackedVector2Array([Vector2(kx, ky - 13), Vector2(kx + 15, ky),
		Vector2(kx, ky + 13), Vector2(kx - 15, ky)])
	draw_colored_polygon(body, TEAL)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, INK, 2.0)
	draw_polyline(PackedVector2Array([Vector2(kx, ky + 13), Vector2(kx - 6, ky + 25),
		Vector2(kx + 4, ky + 37), Vector2(kx - 4, ky + 48)]), INK, 2.0)
	if Rules.crashed(flight):
		draw_line(Vector2(kx - 10, ky - 10), Vector2(kx + 10, ky + 10), RUST, 4.0)
		draw_line(Vector2(kx + 10, ky - 10), Vector2(kx - 10, ky + 10), RUST, 4.0)
	elif Rules.finished(flight):
		draw_polyline(PackedVector2Array([Vector2(kx - 10, ky), Vector2(kx - 3, ky + 7),
			Vector2(kx + 10, ky - 8)]), INK, 3.0)


func _draw_guide() -> void:
	var center := Vector2(44.0, 44.0)
	draw_circle(center, 36.0, MIST)
	draw_arc(center, 12.0 + 22.0 * guide_level, 0.0, TAU, 48, TEAL, 3.0)


func _draw_turbulence() -> void:
	var width: float = size.x - BAR_MARGIN * 2.0
	var y: float = size.y - BAR_HEIGHT - BAR_MARGIN * 0.5
	draw_rect(Rect2(BAR_MARGIN, y, width, BAR_HEIGHT), INK, false, 2.0)
	var fill: float = clampf(Rules.turbulence(flight), 0.0, 1.0) * width
	draw_rect(Rect2(BAR_MARGIN, y, fill, BAR_HEIGHT), RUST if fill > width * 0.6 else TEAL)
	var mark: float = BAR_MARGIN + width * 0.35
	draw_line(Vector2(mark, y - 4.0), Vector2(mark, y + BAR_HEIGHT + 4.0), INK, 2.0)
