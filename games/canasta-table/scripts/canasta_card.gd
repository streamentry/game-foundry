extends "res://scripts/kit/card_face.gd"
## A playing card for a 108-card pack: the kit's drawn card plus the joker and the mark
## for a wild two. Wild cards (twos and jokers) carry a drawn star, so wildness never
## rests on colour or on the word. rank "JK" is a joker. `note_name` overrides the
## spoken name (the board adds "selected").

var note_name := ""


func _update_name() -> void:
	if note_name != "":
		accessibility_name = note_name
	elif face_down:
		accessibility_name = "Face-down card"
	elif rank == "JK":
		accessibility_name = "Joker, wild"
	elif rank == "2":
		accessibility_name = "2 of %s, wild" % SUIT_NAME.get(suit, suit)
	else:
		accessibility_name = "%s of %s" % [RANK_NAME.get(rank, rank), SUIT_NAME.get(suit, suit)]
	tooltip_text = accessibility_name


## A five-point star as a polygon centred on c.
static func star_points(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rad := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	return pts


static func draw_star(ci: CanvasItem, c: Vector2, outer: float, fill: Color, edge: Color) -> void:
	var pts := star_points(c, outer, outer * 0.42)
	ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, edge, maxf(outer * 0.12, 1.2), true)


func _draw() -> void:
	if face_down:
		super._draw()
		return
	if rank == "JK":
		_draw_joker()
		return
	super._draw()
	if rank == "2":
		var lift := -10.0 if lifted else 0.0
		var w := size.x
		draw_star(self, Vector2(w * 0.78, lift + w * 0.2), w * 0.15, look.get("select", Color("#CFA24A")), look.get("ink", Color("#1B1A14")))


func _draw_joker() -> void:
	_update_name()
	var lift := -10.0 if lifted else 0.0
	var r := Rect2(Vector2(0, lift), size)
	var rad: int = look.get("radius", 9)
	var paper: Color = look.get("paper", Color("#FFFDF8"))
	var ink: Color = look.get("ink", Color("#1D1B20"))
	var gold: Color = look.get("select", Color("#CFA24A"))
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.16 if not lifted else 0.24)
	sh.set_corner_radius_all(rad)
	draw_style_box(sh, Rect2(r.position + Vector2(0, 3 if not lifted else 7), r.size))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	sb.bg_color = paper
	sb.border_color = gold if lifted else look.get("edge", Color(0, 0, 0, 0.22))
	sb.set_border_width_all(3 if lifted else 1)
	if has_focus():
		sb.border_color = ink
		sb.set_border_width_all(3)
	draw_style_box(sb, r)
	var w := size.x
	var c := r.position + r.size / 2.0
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(ink, 0.35)
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(maxi(rad - 3, 2))
	draw_style_box(ring, r.grow(-5))
	draw_star(self, c, w * 0.34, gold, ink)
	draw_star(self, r.position + Vector2(w * 0.2, w * 0.2), w * 0.11, gold, ink)
	draw_star(self, r.position + Vector2(w * 0.8, r.size.y - w * 0.2), w * 0.11, gold, ink)
	if dimmed or disabled:
		var veil := StyleBoxFlat.new()
		veil.bg_color = Color(paper, 0.55)
		veil.set_corner_radius_all(rad)
		draw_style_box(veil, r)
