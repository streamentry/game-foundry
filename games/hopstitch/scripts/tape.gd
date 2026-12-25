extends Control
## A tape measure: how far each side has come, from its start to the point across.

const Sewn = preload("res://scripts/sewn.gd")
const R = preload("res://scripts/rules.gd")

var host = null
static var _span := {}


## 0 at the start, 1 with every button home. Counts rows, so any side reads the same way.
static func progress(st: Dictionary, side: int) -> float:
	var tip: int = R.point(R.goal_of(st, side))[0]
	if _span.is_empty():
		var far := 0
		var near := 0
		for h in R.point(R.start_of(st, side)):
			far += R.distance(h, tip)
		for h in R.point(R.goal_of(st, side)):
			near += R.distance(h, tip)
		_span = {"far": far, "near": near}
	var now := 0
	for h in R.holes_of(st, side):
		now += R.distance(h, tip)
	return clampf(float(_span["far"] - now) / float(_span["far"] - _span["near"]), 0.0, 1.0)


func _draw() -> void:
	if host == null or host.st.is_empty():
		return
	var pal: Dictionary = host.pal
	if is_layout_rtl():
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	var h := 15.0
	var top := size.y - h - 1.0
	var bar := Rect2(4, top, size.x - 8, h)
	var box := StyleBoxFlat.new()
	box.bg_color = pal["tape"]
	box.border_color = pal["on_tape"]
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	draw_style_box(box, bar)
	var r := 11.0
	var from := bar.position.x + r + 2.0
	var length := bar.size.x - r * 2.0 - 4.0
	for i in 21:
		var x := from + length * i / 20.0
		draw_line(Vector2(x, bar.end.y - 1), Vector2(x, bar.end.y - (10 if i % 10 == 0 else (7 if i % 2 == 0 else 4))), pal["on_tape"], 1.5)
	var order := range(host.st["n"])
	order.sort_custom(func(a: int, b: int) -> bool: return progress(host.st, a) < progress(host.st, b))
	var last := -99.0
	var drift := 0.0
	var places := {}
	for side in order:  # buttons at the same mark stand side by side
		last = maxf(from + length * progress(host.st, side), last + r * 1.9)
		places[side] = last
		drift += last - (from + length * progress(host.st, side))
	var first: float = places[order[0]]
	var over := clampf(drift / order.size(), maxf(0.0, last - (from + length)), maxf(0.0, first - from))
	for side in order:  # the pin points at the true mark, also when a button had to move over
		var x: float = places[side] - over
		var mark := from + length * progress(host.st, side)
		draw_line(Vector2(x, top - 4), Vector2(mark, top + 5), pal["ink"], 2.0, true)
		draw_circle(Vector2(mark, top + 5), 2.4, pal["on_tape"], true, -1.0, true)
	for side in order:
		Sewn.button(self, Vector2(places[side] - over, top - r - 3.0), r, R.start_of(host.st, side))
