extends Control
## Custom-drawn tea stall: a lantern, the guest, a counter, a teacup when calm, and the openness track.
## Shape and position carry meaning as well as colour: the opening threshold has a diamond,
## the storm cell is at the far left, and the pointer is a triangle.
## Gestures on the board are consumed here so they never scroll the page.

const Palette = preload("res://scripts/palette.gd")
const Feel = preload("res://scripts/feel.gd")

const STORM_AT: int = -3
const TRACK_TOP: int = 6
const CUP_W: float = 18.0
const CUP_H: float = 12.0
const CUP_PITCH: float = 26.0
const CUPS_FROM: float = 0.30
const CUPS_TO: float = 0.95

var view: Dictionary = {}
var motion_enabled: bool = true
var gestures_seen: int = 0
var _clock: float = 0.0
var _pointer_from: float = 0.0
var _pointer_to: float = 0.0
var _glide_t: float = 1.0
var _has_pointer: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("board")


func set_view(next_view: Dictionary) -> void:
	var target: float = float(clampi(int(next_view.get("openness", 0)), STORM_AT, TRACK_TOP))
	if _has_pointer and motion_enabled:
		if target != _pointer_to:
			_pointer_from = pointer_value()
			_pointer_to = target
			_glide_t = 0.0
	else:
		_pointer_from = target
		_pointer_to = target
		_glide_t = 1.0
	_has_pointer = true
	view = next_view
	queue_redraw()


## Reduce motion off: the lantern breathes slowly and the pointer glides. On: nothing moves and the pointer snaps.
func set_motion(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled)
	if not enabled:
		_glide_t = 1.0
	queue_redraw()


## The pointer's drawn openness, in openness units. Mid-glide it eases toward the new target.
func pointer_value() -> float:
	return Feel.glide(_pointer_from, _pointer_to, _glide_t)


func advance(delta: float) -> void:
	if _glide_t < 1.0:
		_glide_t = minf(1.0, _glide_t + maxf(delta, 0.0) / Feel.GLIDE_TIME)
		queue_redraw()


## Which stage picture shows the outcome. Unknown outcomes keep the guest at the stall.
static func scene_for(outcome: String) -> String:
	match outcome:
		"revealed":
			return "two_cups"
		"stormed":
			return "empty_stool"
		"left":
			return "turned_away"
		_:
			return "guest"


func _process(delta: float) -> void:
	_clock += delta
	advance(delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton \
			or event is InputEventMouseMotion:
		gestures_seen += 1
		accept_event()


func _draw() -> void:
	var area: Vector2 = get_size()
	draw_rect(Rect2(Vector2.ZERO, area), Palette.PAPER)
	if view.is_empty():
		return
	var counter_y: float = area.y * 0.78
	var scene: String = "guest"
	if not bool(view.get("over", false)):
		scene = scene_for(String(view.get("outcome", "")))
	_draw_track(area)
	_draw_lantern(area, counter_y)
	var tally: Array = view.get("tally", [])
	var show_cups: bool = scene == "guest" and bool(view.get("over", false)) and not tally.is_empty()
	if not show_cups:
		match scene:
			"empty_stool":
				_draw_stool(area, counter_y)
			"turned_away":
				_draw_turned_away(area, counter_y)
			_:
				_draw_guest(area, counter_y)
	draw_rect(Rect2(0.0, counter_y, area.x, area.y - counter_y), Palette.COUNTER)
	draw_line(Vector2(0.0, counter_y), Vector2(area.x, counter_y), Palette.INK, 4.0)
	if show_cups:
		_draw_cups(area, counter_y, tally)
	elif scene == "two_cups":
		_draw_teacup(area, counter_y, 0.42, true)
		_draw_teacup(area, counter_y, 0.54, true)
	elif int(view.get("calm", 0)) > 0:
		_draw_teacup(area, counter_y, 0.42, false)


func _draw_track(area: Vector2) -> void:
	var cells: int = TRACK_TOP - STORM_AT + 1
	var cell_w: float = (area.x - 32.0) / float(cells)
	var openness: int = int(view.get("openness", 0))
	var threshold: int = int(view.get("threshold", 0))
	for i in range(cells):
		var value: int = STORM_AT + i
		var rect := Rect2(16.0 + float(i) * cell_w + 2.0, 6.0, cell_w - 4.0, 16.0)
		var color: Color = Palette.CELL_EMPTY
		if value <= STORM_AT:
			color = Palette.CELL_STORM
		elif value <= openness:
			color = Palette.CELL_FILL
		draw_rect(rect, color)
		if value == threshold:
			var cx: float = rect.get_center().x
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, 0.0), Vector2(cx + 5.0, 4.0), Vector2(cx, 10.0), Vector2(cx - 5.0, 4.0)
			]), Palette.INK)
	var px: float = 16.0 + (pointer_value() - float(STORM_AT)) * cell_w + cell_w * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(px, 24.0), Vector2(px - 6.0, 32.0), Vector2(px + 6.0, 32.0)]), Palette.INK)


func _draw_lantern(area: Vector2, counter_y: float) -> void:
	var lit: bool = bool(view.get("over", false)) == false
	var center := Vector2(area.x * 0.18, counter_y * 0.52)
	draw_line(Vector2(center.x, 40.0), Vector2(center.x, center.y - 16.0), Palette.INK, 2.0)
	if lit and motion_enabled:
		var glow: float = 26.0 + sin(_clock * 2.0) * 3.0
		draw_circle(center, glow, Color(Palette.LANTERN, 0.25))
	draw_circle(center, 16.0, Palette.LANTERN if lit else Palette.CELL_EMPTY)
	draw_arc(center, 20.0, 0.0, TAU, 24, Palette.INK, 2.0)


func _draw_guest(area: Vector2, counter_y: float) -> void:
	var outcome: String = String(view.get("outcome", ""))
	var center_x: float = area.x * 0.7
	var head := Vector2(center_x, counter_y * 0.56)
	draw_rect(Rect2(center_x - 28.0, head.y + 20.0, 56.0, counter_y - head.y - 20.0), Palette.GUEST)
	draw_circle(head, 18.0, Palette.GUEST)
	draw_circle(head + Vector2(-7.0, -3.0), 2.5, Palette.INK)
	draw_circle(head + Vector2(7.0, -3.0), 2.5, Palette.INK)
	var warm: bool = int(view.get("openness", 0)) >= int(view.get("threshold", 0)) - 1 or outcome == "revealed"
	if warm:
		draw_arc(head + Vector2(0.0, 5.0), 8.0, 0.2, PI - 0.2, 10, Palette.INK, 3.0)
	else:
		draw_line(head + Vector2(-8.0, 9.0), head + Vector2(8.0, 9.0), Palette.INK, 3.0)


## The guest has left the stall in a storm: only the empty stool remains where they sat.
func _draw_stool(area: Vector2, counter_y: float) -> void:
	var center_x: float = area.x * 0.7
	var seat_y: float = counter_y - 22.0
	draw_rect(Rect2(center_x - 22.0, seat_y, 44.0, 8.0), Palette.GUEST)
	draw_line(Vector2(center_x - 16.0, seat_y + 8.0), Vector2(center_x - 16.0, counter_y), Palette.INK, 3.0)
	draw_line(Vector2(center_x + 16.0, seat_y + 8.0), Vector2(center_x + 16.0, counter_y), Palette.INK, 3.0)


## The guest turns their back and leaves: a smaller back view, no face, shifted to the right.
func _draw_turned_away(area: Vector2, counter_y: float) -> void:
	var k: float = 0.75
	var center_x: float = area.x * 0.86
	var head := Vector2(center_x, counter_y * 0.56)
	draw_rect(Rect2(center_x - 28.0 * k, head.y + 20.0 * k, 56.0 * k, counter_y - head.y - 20.0 * k), Palette.GUEST)
	draw_circle(head, 18.0 * k, Palette.GUEST)
	draw_arc(head, 18.0 * k, 0.0, TAU, 24, Palette.INK, 1.5)


func _draw_teacup(area: Vector2, counter_y: float, x_frac: float, steam: bool) -> void:
	var base := Vector2(area.x * x_frac, counter_y - 4.0)
	draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), Palette.CUP)
	draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), Palette.INK, false, 2.0)
	draw_arc(base + Vector2(13.0, -7.0), 5.0, -PI * 0.5, PI * 0.5, 8, Palette.INK, 2.0)
	if steam:
		var top: float = base.y - 14.0
		for dx in [-4.0, 4.0]:
			var x: float = base.x + float(dx)
			draw_polyline(PackedVector2Array([
				Vector2(x, top - 3.0), Vector2(x - 3.0, top - 7.0), Vector2(x + 2.0, top - 11.0)
			]), Palette.INK, 2.0)


## Which cup shape shows a visit's outcome: a full cup, an upturned cup, or an empty outline.
static func cup_kind(outcome: String) -> String:
	match outcome:
		"revealed":
			return "full"
		"stormed":
			return "upturned"
		_:
			return "empty"


## One cup per visit along the counter, in ledger order. Shape carries the outcome; colour is unchanged.
func _draw_cups(area: Vector2, counter_y: float, tally: Array) -> void:
	var x0: float = area.x * CUPS_FROM
	var spacing: float = (area.x * CUPS_TO - x0) / float(tally.size())
	var k: float = minf(1.0, spacing / CUP_PITCH)
	for i in range(tally.size()):
		var base := Vector2(x0 + (float(i) + 0.5) * spacing, counter_y - 2.0 * k)
		match cup_kind(String(tally[i])):
			"full":
				_draw_full_cup(base, k)
			"upturned":
				_draw_upturned_cup(base, k)
			_:
				_draw_empty_cup(base, k)


func _draw_full_cup(base: Vector2, k: float) -> void:
	var w: float = CUP_W * k
	var h: float = CUP_H * k
	var body := Rect2(base.x - w * 0.5, base.y - h, w, h)
	draw_rect(body, Palette.CUP)
	draw_rect(body, Palette.INK, false, 2.0)
	draw_arc(Vector2(base.x + w * 0.5, base.y - h * 0.5), h * 0.4, -PI * 0.5, PI * 0.5, 8, Palette.INK, 2.0)
	for dx in [-3.0, 3.0]:
		var x: float = base.x + float(dx) * k
		var top: float = body.position.y
		draw_polyline(PackedVector2Array([
			Vector2(x, top - 1.0 * k), Vector2(x - 2.0 * k, top - 5.0 * k), Vector2(x + 2.0 * k, top - 9.0 * k)
		]), Palette.INK, 2.0)


func _draw_upturned_cup(base: Vector2, k: float) -> void:
	var w: float = CUP_W * k
	var h: float = CUP_H * k
	var body := Rect2(base.x - w * 0.5, base.y - h, w, h)
	draw_rect(body, Palette.CUP)
	draw_rect(body, Palette.INK, false, 2.0)
	draw_arc(Vector2(base.x - w * 0.5, base.y - h * 0.5), h * 0.4, PI * 0.5, PI * 1.5, 8, Palette.INK, 2.0)
	draw_line(Vector2(base.x - w * 0.5, base.y), Vector2(base.x + w * 0.5, base.y), Palette.INK, 3.0)
	draw_line(Vector2(base.x - w * 0.75, base.y + 2.0 * k), Vector2(base.x + w * 0.75, base.y + 2.0 * k), Palette.INK, 2.0)


func _draw_empty_cup(base: Vector2, k: float) -> void:
	var w: float = CUP_W * k
	var h: float = CUP_H * k
	var body := Rect2(base.x - w * 0.5, base.y - h, w, h)
	draw_rect(body, Palette.INK, false, 2.0)
	draw_arc(Vector2(base.x + w * 0.5, base.y - h * 0.5), h * 0.4, -PI * 0.5, PI * 0.5, 8, Palette.INK, 2.0)
