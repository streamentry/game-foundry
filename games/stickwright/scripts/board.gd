extends Control

signal edge_pressed(id: int)
const Rules = preload("res://scripts/rules.gd")
const STEP := 100.0
const OFFSET := 25.0
const INK = Color("#233F40")
const WOOD = Color("#985125")
const GUIDE = Color("#A6A39A")
var mask := 0
var selected := -1
var solved := false
var buttons: Array[Button] = []

func _ready() -> void:
	custom_minimum_size = Vector2(350, 350)
	for r in range(7):
		for c in range(7):
			var id := Rules.edge_at(r, c)
			if id < 0:
				continue
			var b := Button.new()
			b.position = point(r, c) - Vector2(24, 24)
			b.size = Vector2(48, 48)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.flat = true
			for style in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
			var focus := StyleBoxFlat.new()
			focus.bg_color = Color(0,0,0,0)
			focus.border_color = INK
			focus.set_border_width_all(2)
			focus.set_corner_radius_all(8)
			b.add_theme_stylebox_override("focus", focus)
			b.tooltip_text = "Edge %d, row %d, column %d" % [id + 1, r + 1, c + 1]
			b.pressed.connect(func(): edge_pressed.emit(id))
			add_child(b)
			buttons.append(b)

func point(r: int, c: int) -> Vector2:
	return Vector2(OFFSET + c * STEP / 2.0, OFFSET + r * STEP / 2.0)

func display(new_mask: int, source: int, finished: bool) -> void:
	mask = new_mask
	selected = source
	solved = finished
	for b in buttons:
		b.disabled = solved
	queue_redraw()

func _draw() -> void:
	for r in range(7):
		for c in range(7):
			var id := Rules.edge_at(r, c)
			if id < 0:
				continue
			var mid := point(r,c)
			var v := Vector2(43, 0) if r % 2 == 0 else Vector2(0, 43)
			if (mask & (1 << id)) != 0:
				if id == selected:
					draw_line(mid-v, mid+v, INK, 18.0, true)
					draw_circle(mid, 12, INK)
				draw_line(mid-v, mid+v, WOOD if not solved else INK, 9.0, true)
				draw_circle(mid+v, 5, Color("#C58A48"))
			else:
				draw_dashed_line(mid-v, mid+v, GUIDE, 2.0, 6.0, true)
				draw_circle(mid, 3, GUIDE)
	for r in range(0, 7, 2):
		for c in range(0, 7, 2):
			draw_circle(point(r,c), 4, INK)
