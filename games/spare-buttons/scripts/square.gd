extends Button
## One square of linen and what is on it. A Button, so that it has a touch target, keyboard focus
## and a spoken name; everything seen is drawn here.

const Palette = preload("res://scripts/palette.gd")
const ButtonArt = preload("res://scripts/button_art.gd")
const Tray = preload("res://scripts/tray.gd")

var index := 0
var kind := Tray.EMPTY
var coming := Tray.EMPTY
var can_reach := false
var picked := false
var hint := 0  # 0 none, 1 move this one, 2 to here
var hint_kind := Tray.EMPTY
var hidden_kind := false  # while a button is still sliding here


func _init(i: int = 0) -> void:
	index = i
	flat = true
	focus_mode = Control.FOCUS_ALL
	var nothing := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, nothing)
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(0, 0, 0, 0)
	ring.set_border_width_all(2)
	ring.border_color = Palette.INK
	ring.set_corner_radius_all(8)
	add_theme_stylebox_override("focus", ring)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_state(new_kind: int, new_coming: int, reach: bool, is_picked: bool, hinted: int, ghost: int) -> void:
	kind = new_kind
	coming = new_coming
	can_reach = reach
	picked = is_picked
	hint = hinted
	hint_kind = ghost
	queue_redraw()


func _draw() -> void:
	var inner := Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3))
	var linen := StyleBoxFlat.new()
	linen.bg_color = Palette.LINEN
	linen.set_corner_radius_all(7)
	linen.border_color = Palette.LINEN_LINE
	linen.set_border_width_all(1)
	draw_style_box(linen, inner)
	var mid := size / 2.0
	var r := minf(size.x, size.y) * 0.39
	if kind != Tray.EMPTY and not hidden_kind:
		if picked:
			ButtonArt.draw(self, kind, mid - Vector2(0, 3), r * 1.08)
		else:
			ButtonArt.draw(self, kind, mid, r)
	elif coming != Tray.EMPTY and not hidden_kind:
		# A chalk mark: a small button inside a broken ring.
		for i in 10:
			draw_arc(mid, r * 0.86, TAU * i / 10.0, TAU * i / 10.0 + TAU / 20.0, 4, Color(Palette.INK, 0.6), 1.5, true)
		ButtonArt.draw(self, coming, mid, r * 0.56)
	if can_reach:
		var marked := coming != Tray.EMPTY and kind == Tray.EMPTY
		var dot := mid + (Vector2(r, r) * 0.78 if marked else Vector2.ZERO)
		draw_circle(dot, r * (0.17 if marked else 0.2), Color(Palette.INK, 0.6), true, -1.0, true)
	if picked:
		_ring(inner.grow(-1.0), Palette.THREAD, 3.0)
	if hint == 1:
		_stitched(inner.grow(-2.0), Palette.THREAD)
	elif hint == 2:
		_stitched(inner.grow(-2.0), Palette.THREAD)
		if hint_kind != Tray.EMPTY:
			ButtonArt.draw(self, hint_kind, mid, r * 0.8, 0.45)
	if has_focus():
		_ring(inner.grow(-3.0), Palette.INK, 1.5)


func _ring(rect: Rect2, color: Color, width: float) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_border_width_all(int(ceil(width)))
	box.border_color = color
	box.set_corner_radius_all(6)
	draw_style_box(box, rect)


## A border of short stitches, for the hint: a shape, not only a color.
func _stitched(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		for k in 4:
			draw_line(a.lerp(b, (k + 0.15) / 4.0), a.lerp(b, (k + 0.7) / 4.0), color, 3.0, true)
