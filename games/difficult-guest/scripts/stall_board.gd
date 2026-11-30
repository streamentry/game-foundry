extends Control
## Custom-drawn tea stall: a lantern, the guest, a counter, a teacup when calm, and the openness track.
## Shape and position carry meaning as well as colour: the opening threshold has a diamond,
## the storm cell is at the far left, and the pointer is a triangle.
## Gestures on the board are consumed here so they never scroll the page.

const Palette = preload("res://scripts/palette.gd")

const STORM_AT: int = -3
const TRACK_TOP: int = 6

var view: Dictionary = {}
var motion_enabled: bool = true
var gestures_seen: int = 0
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("board")


func set_view(next_view: Dictionary) -> void:
	view = next_view
	queue_redraw()


## Reduce motion off: the lantern breathes slowly. On: nothing moves except what the rules move.
func set_motion(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled)
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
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
	_draw_track(area)
	_draw_lantern(area, counter_y)
	_draw_guest(area, counter_y)
	draw_rect(Rect2(0.0, counter_y, area.x, area.y - counter_y), Palette.COUNTER)
	draw_line(Vector2(0.0, counter_y), Vector2(area.x, counter_y), Palette.INK, 4.0)
	if int(view.get("calm", 0)) > 0:
		_draw_teacup(area, counter_y)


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
	var clamped: int = clampi(openness, STORM_AT, TRACK_TOP)
	var px: float = 16.0 + float(clamped - STORM_AT) * cell_w + cell_w * 0.5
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


func _draw_teacup(area: Vector2, counter_y: float) -> void:
	var base := Vector2(area.x * 0.42, counter_y - 4.0)
	draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), Palette.CUP)
	draw_rect(Rect2(base.x - 11.0, base.y - 14.0, 22.0, 14.0), Palette.INK, false, 2.0)
	draw_arc(base + Vector2(13.0, -7.0), 5.0, -PI * 0.5, PI * 0.5, 8, Palette.INK, 2.0)
