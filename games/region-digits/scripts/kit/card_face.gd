extends Button
## Vendored from shared/parlor-kit — parlor-kit v1 (2026-12-01). Edit there, then run tools/sync_parlor_kit.py.
## A drawn playing card that is still a real Button (focus, keyboard, accessibility,
## hit-testing, test-driven `pressed`). The rank is text and the suit a drawn shape, so
## color is never the only cue. Suits are never printed as characters: the bundled fonts
## have none, and on an iPhone the cards then showed no suit at all. Optional four-color deck for low-vision players.
##
##   const CardFace = preload("res://scripts/kit/card_face.gd")
##   var c := CardFace.new(); c.setup("10", "H", look); parent.add_child(c)
##   c.lifted = true   # selected (rises + outline), c.face_down = true, c.dimmed = true
##
## `look` keys (all optional): paper, ink, red, blue, green, back, back_ink, edge,
## select, font (Font for ranks), radius, four_color (bool).

const SUIT_NAME := {"S": "spades", "H": "hearts", "D": "diamonds", "C": "clubs"}
const RANK_NAME := {"A": "Ace", "K": "King", "Q": "Queen", "J": "Jack"}

var rank := "A"
var suit := "S"
var look: Dictionary = {}
var lifted := false:
	set(v):
		lifted = v
		queue_redraw()
var face_down := false:
	set(v):
		face_down = v
		queue_redraw()
var dimmed := false:
	set(v):
		dimmed = v
		queue_redraw()
var badge := "":  # small caption under the card area, e.g. "crib" or "+2"
	set(v):
		badge = v
		queue_redraw()


func setup(r: String, s: String, l: Dictionary = {}) -> void:
	rank = r
	suit = s
	look = l
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(62, 88)
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	_update_name()
	queue_redraw()


func _update_name() -> void:
	accessibility_name = "Face-down card" if face_down else "%s of %s" % [RANK_NAME.get(rank, rank), SUIT_NAME.get(suit, suit)]
	tooltip_text = accessibility_name


func suit_color() -> Color:
	var red: Color = look.get("red", Color("#B3261E"))
	var ink: Color = look.get("ink", Color("#1D1B20"))
	if look.get("four_color", false):
		match suit:
			"D": return look.get("blue", Color("#1F5AA6"))
			"C": return look.get("green", Color("#2E6B3A"))
	return red if suit in ["H", "D"] else ink


## Draws a suit ("S", "H", "D" or "C") as a shape `size` high and about as wide, centred on `c`.
static func draw_suit(ci: CanvasItem, s: String, c: Vector2, size: float, col: Color) -> void:
	var h := size * 0.5
	match s:
		"D":
			_fill(ci, PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.78, 0), c + Vector2(0, h), c + Vector2(-h * 0.78, 0)]), col)
		"H":
			_fill(ci, _heart(c, h, 1.0), col)
		"S":
			_fill(ci, _heart(c + Vector2(0, -h * 0.12), h * 0.88, -1.0), col)
			_stem(ci, c, h, col)
		"C":
			for d in [Vector2(0, -0.52), Vector2(-0.52, 0.16), Vector2(0.52, 0.16)]:
				ci.draw_circle(c + d * h, h * 0.46, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0, -0.02) * h, h * 0.24, col)
			_stem(ci, c, h, col)


## A heart as one outline; `up` -1 turns it over for the spade.
static func _heart(c: Vector2, h: float, up: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(y + 2.5) * up) * (h / 14.5))
	return pts


static func _stem(ci: CanvasItem, c: Vector2, h: float, col: Color) -> void:
	_fill(ci, PackedVector2Array([c + Vector2(-0.07, 0.1) * h, c + Vector2(0.07, 0.1) * h, c + Vector2(0.36, 1.0) * h, c + Vector2(-0.36, 1.0) * h]), col)


## A filled shape with a smooth edge.
static func _fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, col, 1.0, true)


func _draw() -> void:
	_update_name()
	var r := Rect2(Vector2.ZERO, size)
	var lift := -10.0 if lifted else 0.0
	r.position.y += lift
	var rad: int = look.get("radius", 9)
	var paper: Color = look.get("paper", Color("#FFFDF8"))
	var edge: Color = look.get("edge", Color(0, 0, 0, 0.22))
	# shadow
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.16 if not lifted else 0.24)
	sh.set_corner_radius_all(rad)
	draw_style_box(sh, Rect2(r.position + Vector2(0, 3 if not lifted else 7), r.size))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	sb.border_color = look.get("select", Color("#C8962E")) if lifted else edge
	sb.set_border_width_all(3 if lifted else 1)
	if has_focus():
		sb.border_color = look.get("ink", Color("#1D1B20"))
		sb.set_border_width_all(3)
	if face_down:
		sb.bg_color = look.get("back", Color("#2C4A3E"))
		draw_style_box(sb, r)
		var inner := r.grow(-6)
		var pat := StyleBoxFlat.new()
		pat.draw_center = false
		pat.border_color = Color(look.get("back_ink", Color("#E8D9B0")), 0.55)
		pat.set_border_width_all(2)
		pat.set_corner_radius_all(maxi(rad - 4, 2))
		draw_style_box(pat, inner)
		var c := inner.get_center()
		draw_circle(c, minf(inner.size.x, inner.size.y) * 0.18, Color(look.get("back_ink", Color("#E8D9B0")), 0.45))
		return
	sb.bg_color = paper
	draw_style_box(sb, r)
	var f: Font = look.get("font", get_theme_default_font())
	var col := suit_color()
	var w := r.size.x
	var rank_px := int(clampf(w * 0.36, 16, 34))
	var pip_px := int(clampf(w * 0.30, 16, 30))
	draw_string(f, r.position + Vector2(w * 0.1, rank_px * 1.0), rank, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_px, col)
	var pip := pip_px * 0.7
	draw_suit(self, suit, r.position + Vector2(w * 0.1 + pip * 0.5, rank_px * 1.0 + pip_px * 0.62), pip, col)
	var big := clampf(w * 0.62, 24, 64) * 0.74
	draw_suit(self, suit, r.position + Vector2(w * 0.88 - big * 0.5, r.size.y * 0.86 - big * 0.5), big, col)
	if dimmed or disabled:
		var veil := StyleBoxFlat.new()
		veil.bg_color = Color(paper, 0.55)
		veil.set_corner_radius_all(rad)
		draw_style_box(veil, r)
	if badge != "":
		var bp := int(clampf(w * 0.26, 16, 20))
		var bs := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bp)
		var pill := Rect2(r.position + Vector2((w - bs.x) / 2 - 6, r.size.y - bp - 10), Vector2(bs.x + 12, bp + 6))
		var pb := StyleBoxFlat.new()
		pb.bg_color = look.get("ink", Color("#1D1B20"))
		pb.set_corner_radius_all(int(pill.size.y / 2))
		draw_style_box(pb, pill)
		draw_string(f, pill.position + Vector2(6, bp), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bp, paper)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
		queue_redraw()
