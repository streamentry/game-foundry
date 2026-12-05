extends Control
## The play board: draws the kite, gates, guide ring, Air bar and lift bar from a
## flight state, and turns press or touch into hold signals. Drawing and input
## only; every rule lives in breath_rules.gd. Gestures are accepted here, so a
## hold or drag on the board never scrolls the page around it.

const Rules = preload("res://scripts/breath_rules.gd")
const Palette = preload("res://scripts/palette.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const Bloom = preload("res://scripts/bloom.gd")

const CLEAR_TEXT: String = "CLEARED"
const CLEAR_FONT_SIZE: int = 22
const CLEAR_PAD: float = 16.0
const CLEAR_TILT: float = -4.0

signal hold_started
signal hold_ended

const WINDOW_UNITS: float = 200.0
const KITE_X_SHARE: float = 0.3
const BAR_HEIGHT: float = 14.0
const BAR_MARGIN: float = 12.0
const LIFT_WIDTH: float = 14.0
const LIFT_MARGIN: float = 10.0
const GUIDE_RADIUS: float = 36.0
const HALO_BASE: float = 26.0
const HALO_SWING: float = 8.0

var flight: Dictionary = {}
var guide_level: float = 0.0
var holding: bool = false
## Seconds since the course was cleared; negative means no bloom is playing.
var bloom_elapsed: float = -1.0
## Decorative motion (the halo around the kite). Off under Reduce motion; the
## kite itself still moves only as the rules require.
var motion: bool = true


func _ready() -> void:
	add_to_group("board")
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	clip_contents = true


func show_flight(state: Dictionary, guide: float, is_holding: bool) -> void:
	flight = state
	guide_level = guide
	holding = is_holding
	accessibility_name = _describe()
	queue_redraw()


## Elapsed seconds since the clear; a negative value hides the bloom.
func set_bloom(elapsed: float) -> void:
	bloom_elapsed = elapsed
	queue_redraw()


func set_motion(on: bool) -> void:
	if motion != on:
		motion = on
		queue_redraw()


func lift_fraction() -> float:
	return Rules.lift_share(flight) if not flight.is_empty() else 0.0


func _describe() -> String:
	if flight.is_empty():
		return "Kite board. No flight yet."
	var height: int = roundi(lift_fraction() * 100.0)
	var air: int = roundi(Rules.turbulence(flight) * 100.0)
	var state: String = "holding, lifting" if holding else "letting go, gliding"
	var text: String = "Kite board, %s. Height %d percent. Air %d percent. Gates passed %d of %d." % [
		state, height, air, Rules.passed_gates(flight), flight["course"]["gates"].size()]
	if Rules.finished(flight):
		text += " Course cleared."
	elif Rules.crashed(flight):
		text += " Run lost."
	return text


func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var mouse := event as InputEventMouseButton
	if touch != null:
		_emit_press(touch.pressed)
		accept_event()
	elif mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT:
		_emit_press(mouse.pressed)
		accept_event()
	elif event is InputEventScreenDrag:
		accept_event()


func _emit_press(pressed: bool) -> void:
	if pressed:
		hold_started.emit()
	else:
		hold_ended.emit()


func _draw() -> void:
	draw_style_box(ThemeBuilder.board_box(holding), Rect2(Vector2.ZERO, size))
	if flight.is_empty():
		return
	_draw_gates()
	_draw_kite()
	_draw_clear()
	_draw_guide()
	_draw_halo()
	_draw_lift()
	_draw_air()


func _playfield_height() -> float:
	return size.y - BAR_HEIGHT - BAR_MARGIN * 2.0 - LIFT_MARGIN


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
		draw_rect(Rect2(sx - 8.0, 0.0, 16.0, top), Palette.KRAFT)
		draw_rect(Rect2(sx - 8.0, bottom, 16.0, ground - bottom), Palette.KRAFT)
		var width: float = 4.0 if i == next_index else 2.0
		draw_line(Vector2(sx - 8.0, top), Vector2(sx + 8.0, top), Palette.INK, width)
		draw_line(Vector2(sx - 8.0, bottom), Vector2(sx + 8.0, bottom), Palette.INK, width)
		if i < next_index:
			var mid: float = (top + bottom) * 0.5
			draw_polyline(PackedVector2Array([Vector2(sx - 6, mid), Vector2(sx - 1, mid + 5),
				Vector2(sx + 7, mid - 6)]), Palette.TEAL, 3.0)


func _draw_kite() -> void:
	var kx: float = size.x * KITE_X_SHARE
	var ky: float = _screen_y(float(flight["y"]))
	var body := PackedVector2Array([Vector2(kx, ky - 13), Vector2(kx + 15, ky),
		Vector2(kx, ky + 13), Vector2(kx - 15, ky)])
	draw_colored_polygon(body, Palette.TEAL)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Palette.INK, 2.0)
	draw_polyline(PackedVector2Array([Vector2(kx, ky + 13), Vector2(kx - 6, ky + 25),
		Vector2(kx + 4, ky + 37), Vector2(kx - 4, ky + 48)]), Palette.INK, 2.0)
	if Rules.crashed(flight):
		draw_line(Vector2(kx - 10, ky - 10), Vector2(kx + 10, ky + 10), Palette.RUST, 4.0)
		draw_line(Vector2(kx + 10, ky - 10), Vector2(kx - 10, ky + 10), Palette.RUST, 4.0)
	elif Rules.finished(flight):
		draw_polyline(PackedVector2Array([Vector2(kx - 10, ky), Vector2(kx - 3, ky + 7),
			Vector2(kx + 10, ky - 8)]), Palette.INK, 3.0)


## Clear reward: pennants on the passed gates, the bloom rings from the kite and a
## CLEARED stamp. Drawn only for a finished course.
func _draw_clear() -> void:
	if not Rules.finished(flight):
		return
	_draw_pennants()
	_draw_rings()
	_draw_stamp()


func _draw_pennants() -> void:
	var gates: Array = flight["course"]["gates"]
	for gate_value in gates:
		var gate: Dictionary = gate_value
		var sx: float = _screen_x(float(gate["x"]))
		if sx < -24.0 or sx > size.x + 24.0:
			continue
		var top: float = _screen_y(float(gate["cy"]) + float(gate["h"]) * 0.5)
		var flag := PackedVector2Array([Vector2(sx + 8.0, top - 22.0), Vector2(sx + 22.0, top - 17.0),
			Vector2(sx + 8.0, top - 12.0)])
		draw_colored_polygon(flag, Palette.TEAL)
		var outline := flag.duplicate()
		outline.append(flag[0])
		draw_polyline(outline, Palette.INK, 2.0)


func _draw_rings() -> void:
	if bloom_elapsed < 0.0:
		return
	var center := Vector2(size.x * KITE_X_SHARE, _screen_y(float(flight["y"])))
	var rings: Array = Bloom.rings(maxf(bloom_elapsed, 0.0), not motion)
	for i in range(rings.size()):
		var ring: Dictionary = rings[i]
		var alpha: float = float(ring["alpha"])
		if alpha <= 0.0:
			continue
		var base: Color = Palette.KRAFT if i % 2 == 0 else Palette.TEAL
		var colour := Color(base.r, base.g, base.b, alpha)
		draw_arc(center, float(ring["radius"]), 0.0, TAU, 48, colour, 2.0)


func _draw_stamp() -> void:
	var font: Font = get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font
	var text_size: Vector2 = font.get_string_size(CLEAR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, CLEAR_FONT_SIZE)
	var plate := Vector2(text_size.x + CLEAR_PAD * 2.0, text_size.y + CLEAR_PAD * 2.0)
	var centre := Vector2(size.x * 0.62, size.y * 0.30)
	draw_set_transform(centre, deg_to_rad(CLEAR_TILT), Vector2.ONE)
	var rect := Rect2(-plate * 0.5, plate)
	draw_rect(rect, Palette.PANEL)
	draw_rect(rect, Palette.INK, false, 3.0)
	var baseline := Vector2(-text_size.x * 0.5, -plate.y * 0.5 + CLEAR_PAD + font.get_ascent(CLEAR_FONT_SIZE))
	draw_string(font, baseline, CLEAR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, CLEAR_FONT_SIZE, Palette.INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Decorative halo that breathes around the kite. Drawn only with motion on.
func _draw_halo() -> void:
	if not motion:
		return
	var center := Vector2(size.x * KITE_X_SHARE, _screen_y(float(flight["y"])))
	draw_arc(center, HALO_BASE + HALO_SWING * guide_level, 0.0, TAU, 40, Palette.KRAFT, 2.0)


func _draw_guide() -> void:
	var center := Vector2(44.0, 44.0)
	draw_circle(center, GUIDE_RADIUS, Palette.MIST)
	draw_arc(center, 12.0 + 22.0 * guide_level, 0.0, TAU, 48, Palette.PANEL, 3.0)


## Lift bar on the right edge: fills while the kite is high. An arrow marks a held input.
func _draw_lift() -> void:
	var x: float = size.x - LIFT_MARGIN - LIFT_WIDTH
	var top: float = BAR_MARGIN
	var height: float = _playfield_height()
	draw_rect(Rect2(x, top, LIFT_WIDTH, height), Palette.INK, false, 2.0)
	var fill: float = lift_fraction() * height
	draw_rect(Rect2(x, top + height - fill, LIFT_WIDTH, fill), Palette.TEAL)
	if holding:
		var ax: float = x + LIFT_WIDTH * 0.5
		draw_polyline(PackedVector2Array([Vector2(ax - 9, top + 16), Vector2(ax, top + 6),
			Vector2(ax + 9, top + 16)]), Palette.INK, 3.0)


func _draw_air() -> void:
	var width: float = size.x - BAR_MARGIN * 2.0
	var y: float = size.y - BAR_HEIGHT - BAR_MARGIN * 0.5
	draw_rect(Rect2(BAR_MARGIN, y, width, BAR_HEIGHT), Palette.INK, false, 2.0)
	var share: float = clampf(Rules.turbulence(flight), 0.0, 1.0)
	var fill: float = share * width
	draw_rect(Rect2(BAR_MARGIN, y, fill, BAR_HEIGHT), Palette.RUST if share > 0.6 else Palette.TEAL)
	var mark: float = BAR_MARGIN + width * 0.6
	draw_line(Vector2(mark, y - 4.0), Vector2(mark, y + BAR_HEIGHT + 4.0), Palette.INK, 2.0)
