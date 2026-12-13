extends Button
## An open end of the chain. It always shows the number the next tile must match, as pips.
## While a chosen tile fits here it lights up (gold fill and an arrow pointing outward) and
## becomes tappable; otherwise it is a dashed outline that ignores taps.
const Tile = preload("res://scripts/domino_tile.gd")

var value := 0
var side := "r"
var vis := 30.0  # drawn square, centred in the (larger) touch area
var lit := false:
	set(v):
		lit = v
		mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_ALL if v else Control.FOCUS_NONE
		queue_redraw()
var look: Dictionary = {}
var ghost_col := Color(0, 0, 0, 0)  # outline colour on light backgrounds (sheets); default is the table ivory


func setup(l: Dictionary) -> void:
	look = l
	text = ""
	flat = true
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	lit = false


func _draw() -> void:
	var gold: Color = look.get("gold", Color("#C9892B"))
	var on_table: Color = look.get("on_table", Color("#F4EBD3"))
	var c := size / 2.0
	var r := Rect2(c - Vector2(vis, vis) / 2.0, Vector2(vis, vis))
	var rad := int(clampf(vis * 0.16, 3.0, 10.0))
	var ink: Color = look.get("ink", Color("#1B1F1D"))
	if lit:
		var sb := StyleBoxFlat.new()
		sb.bg_color = gold
		sb.set_corner_radius_all(rad)
		sb.anti_aliasing = true
		sb.border_color = look.get("ivory", Color("#F6EDD6"))
		sb.set_border_width_all(2)
		sb.shadow_color = Color(gold, 0.5)
		sb.shadow_size = 6
		draw_style_box(sb, r)
		var arrow_x := -1.0 if side == "l" else 1.0
		var tip := Vector2(c.x + arrow_x * (vis / 2.0 + 9.0), c.y)
		var base := c.x + arrow_x * (vis / 2.0 + 1.0)
		draw_colored_polygon(PackedVector2Array([tip, Vector2(base, c.y - 8), Vector2(base, c.y + 8)]), on_table)
		_pips(r, ink)
	else:
		var col: Color = ghost_col if ghost_col.a > 0.0 else Color(on_table, 0.62)
		var tl := r.position
		var tr := Vector2(r.end.x, r.position.y)
		var br := r.end
		var bl := Vector2(r.position.x, r.end.y)
		for seg in [[tl, tr], [tr, br], [br, bl], [bl, tl]]:
			draw_dashed_line(seg[0], seg[1], col, 2.0, 6.0, true, true)
		_pips(r, col)
	if has_focus():
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = on_table
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(rad + 3)
		ring.expand_margin_left = 4.0
		ring.expand_margin_right = 4.0
		ring.expand_margin_top = 4.0
		ring.expand_margin_bottom = 4.0
		draw_style_box(ring, r)


func _pips(r: Rect2, col: Color) -> void:
	if value == 0:
		# A blank end: a small hollow ring so an empty square never reads as "nothing here".
		draw_arc(r.get_center(), vis * 0.16, 0.0, TAU, 20, col, 2.0, true)
		return
	var pad := vis * 0.12
	var inner := r.grow(-pad)
	var rad := maxf(2.0, vis * 0.09)
	for p in Tile.PIPS[clampi(value, 0, 6)]:
		draw_circle(inner.position + Vector2(p.x * inner.size.x, p.y * inner.size.y), rad, col)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
