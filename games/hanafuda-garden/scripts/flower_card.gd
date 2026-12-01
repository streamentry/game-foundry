extends Button
## Hanafuda month card drawn from primitives (original art, no traditional imagery).
## A real Button: focus, keyboard, pressed and accessibility_name all work.
## Front: month number and short month name on a colour band, an emblem built from
## shapes, and a category word pill with a shape mark (never colour alone).
##
##   const FlowerCard = preload("res://scripts/flower_card.gd")
##   var c := FlowerCard.new(); c.setup(bold_font); c.set_card(card_id); parent.add_child(c)

const Look = preload("res://scripts/kit/skin.gd")
const R = preload("res://scripts/rules.gd")

const WASHI := Color("#FBF5E9")
const SUMI := Color("#211E1B")
const GOLD_LEAF := Color("#D2AE5C")
const MAT := Color("#3E5B4A")
const FOCUS_RING := Color("#F2EADB")
const MIN_SIZE := Vector2(82, 108)
const MIN_CONTRAST := 4.5
const BAND_PX := 16
const PILL_PX := 16
const MONTH_BAND := [
	Color("#2F5D3A"), Color("#8E3B5B"), Color("#D98AA0"), Color("#6C5B9E"),
	Color("#3D4FA0"), Color("#B8344F"), Color("#9C6B3C"), Color("#6E7F4A"),
	Color("#C98A1E"), Color("#B5452A"), Color("#3F6E6A"), Color("#5C4A7A"),
]
const MONTH_SHORT := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const CATEGORY := {
	"bright": "Bright", "rain bright": "Bright", "animal": "Animal",
	"ribbon": "Ribbon", "red poem": "Ribbon", "blue": "Ribbon", "plain": "Plain",
}

var card_id := -1
var font_bold: Font
var lifted := false:
	set(v):
		lifted = v
		queue_redraw()
var ring := false:
	set(v):
		ring = v
		_update_name()
		queue_redraw()
var dimmed := false:
	set(v):
		dimmed = v
		queue_redraw()
var face_down := false:
	set(v):
		face_down = v
		_update_name()
		queue_redraw()
var _band := Color("#2F5D3A")
var _band_ink := WASHI


static func category(kind: String) -> String:
	return CATEGORY.get(kind, "Plain")


func setup(bold: Font) -> void:
	font_bold = bold
	text = ""
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = MIN_SIZE
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	add_theme_stylebox_override("focus", Look.focus_ring(FOCUS_RING, 10))
	queue_redraw()


## Shows the card with this id (0..47). Cheap: only redraws.
func set_card(id: int) -> void:
	card_id = id
	face_down = false
	_fit_band(R.CARDS[id]["month"])
	_update_name()
	queue_redraw()


## A face-down opponent card: washi back with a gold disc.
func set_back() -> void:
	card_id = -1
	face_down = true


func _update_name() -> void:
	if face_down:
		accessibility_name = "Computer card, face down"
	elif card_id >= 0:
		var a: Dictionary = R.CARDS[card_id]
		accessibility_name = "%s, month %d, %s" % [a["plant"], a["month"], a["kind"]]
		if ring:
			accessibility_name += ", matches"
	tooltip_text = accessibility_name


## Band colour darkened or lightened until its text reaches 4.5:1 with washi or sumi.
func _fit_band(m: int) -> void:
	var fill: Color = MONTH_BAND[m - 1]
	var n := 0
	if Look.contrast(WASHI, fill) >= Look.contrast(SUMI, fill):
		_band_ink = WASHI
		while Look.contrast(WASHI, fill) < MIN_CONTRAST and n < 40:
			fill = fill.darkened(0.03)
			n += 1
	else:
		_band_ink = SUMI
		while Look.contrast(SUMI, fill) < MIN_CONTRAST and n < 40:
			fill = fill.lightened(0.03)
			n += 1
	_band = fill


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var f: Font = font_bold if font_bold != null else ThemeDB.fallback_font
	if face_down:
		_draw_back(r)
	elif card_id >= 0:
		_draw_front(r, f)
	if dimmed:
		draw_style_box(_box(Color(0.12, 0.1, 0.09, 0.42), 10), r)


func _draw_front(r: Rect2, f: Font) -> void:
	var a: Dictionary = R.CARDS[card_id]
	var m: int = a["month"]
	var cat := category(a["kind"])
	var edged := lifted or ring
	_shadow(r, lifted)
	var body := _box(WASHI, 10)
	body.border_color = GOLD_LEAF if edged else Color(SUMI, 0.35)
	body.set_border_width_all(3 if edged else 1)
	draw_style_box(body, r)
	var inner := r.grow(-3.0 if edged else -1.0)
	var band_h := floorf(inner.size.y * 0.26)
	var band_rect := Rect2(inner.position, Vector2(inner.size.x, band_h))
	var band := _box(_band, 0)
	band.corner_radius_top_left = 8
	band.corner_radius_top_right = 8
	draw_style_box(band, band_rect)
	draw_string(f, Vector2(inner.position.x, band_rect.position.y + band_h * 0.5 + 6.0),
		"%d · %s" % [m, MONTH_SHORT[m - 1]], HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, BAND_PX, _band_ink)
	var tw := f.get_string_size(cat, HORIZONTAL_ALIGNMENT_LEFT, -1, PILL_PX).x
	var pill_w := tw + 16.0
	var pill_h := 22.0
	var pill_y := inner.end.y - pill_h - 6.0
	var pill_x := inner.position.x + (inner.size.x - pill_w) * 0.5
	draw_style_box(_box(SUMI, 11), Rect2(pill_x, pill_y, pill_w, pill_h))
	draw_string(f, Vector2(pill_x + 8.0, pill_y + 16.0), cat, HORIZONTAL_ALIGNMENT_LEFT, -1, PILL_PX, WASHI)
	var top := band_rect.end.y + 4.0
	# Shape mark sits in the emblem's top-left corner, so the pill keeps its width.
	_mark(cat, Vector2(inner.position.x + 10.0, top + 8.0))
	var area := Rect2(inner.position.x + 6.0, top, inner.size.x - 12.0, pill_y - top - 4.0)
	_emblem(m, area.get_center(), minf(area.size.x, area.size.y) * 0.5)


func _draw_back(r: Rect2) -> void:
	_shadow(r, false)
	var body := _box(WASHI, 10)
	body.border_color = Color(SUMI, 0.35)
	body.set_border_width_all(1)
	draw_style_box(body, r)
	var inner := r.grow(-5.0)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = MAT
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	draw_style_box(frame, inner)
	draw_circle(inner.get_center(), minf(inner.size.x, inner.size.y) * 0.22, GOLD_LEAF)


func _shadow(r: Rect2, strong: bool) -> void:
	draw_style_box(_box(Color(0, 0, 0, 0.30 if strong else 0.18), 10), Rect2(r.position + Vector2(0, 3), r.size))


func _box(fill: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s


func _mark(cat: String, c: Vector2) -> void:
	match cat:
		"Bright":
			_star(c, 6.0, 2.6, Color("#A8741A"))
		"Animal":
			draw_circle(c, 4.5, SUMI)
			draw_circle(c, 3.0, WASHI)
		"Ribbon":
			draw_rect(Rect2(c - Vector2(6.0, 2.5), Vector2(12.0, 5.0)), SUMI)
		_:
			draw_circle(c, 3.0, SUMI)


## Sizes the card to a width; height keeps the card proportion.
func fit(w: float) -> void:
	custom_minimum_size = Vector2(w, roundf(w * 1.3))


# ── emblems (drawn with shapes; u = unit radius of the emblem area) ─────────
func _p(c: Vector2, u: float, x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * u


func _tri(a: Vector2, b: Vector2, d: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, d]), col)


func _ellipse(center: Vector2, rx: float, ry: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var t := TAU * i / 20.0
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry).rotated(rot))
	draw_colored_polygon(pts, col)


func _star(c: Vector2, outer: float, inner: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := outer if i % 2 == 0 else inner
		var t := -PI / 2.0 + TAU * i / 10.0
		pts.append(c + Vector2(cos(t), sin(t)) * rr)
	draw_colored_polygon(pts, col)


func _emblem(m: int, c: Vector2, u: float) -> void:
	match m:
		1: _pine(c, u)
		2: _plum(c, u)
		3: _cherry(c, u)
		4: _wisteria(c, u)
		5: _iris(c, u)
		6: _peony(c, u)
		7: _clover(c, u)
		8: _moon(c, u)
		9: _chrysanthemum(c, u)
		10: _maple(c, u)
		11: _willow(c, u)
		_: _paulownia(c, u)


func _pine(c: Vector2, u: float) -> void:
	draw_rect(Rect2(_p(c, u, -0.08, 0.55), Vector2(0.16, 0.36) * u), Color("#5A3E2B"))
	_tri(_p(c, u, 0, -0.95), _p(c, u, -0.55, -0.05), _p(c, u, 0.55, -0.05), Color("#2F5D3A"))
	_tri(_p(c, u, 0, -0.45), _p(c, u, -0.72, 0.3), _p(c, u, 0.72, 0.3), Color("#4E7A4F"))
	_tri(_p(c, u, 0, 0.0), _p(c, u, -0.9, 0.6), _p(c, u, 0.9, 0.6), Color("#2F5D3A"))


func _plum(c: Vector2, u: float) -> void:
	for k in 5:
		var t := -PI / 2.0 + TAU * k / 5.0
		draw_circle(c + Vector2(cos(t), sin(t)) * 0.45 * u, 0.36 * u, Color("#8E3B5B"))
	draw_circle(c, 0.16 * u, GOLD_LEAF)


func _cherry(c: Vector2, u: float) -> void:
	for k in 5:
		var t := -PI / 2.0 + TAU * k / 5.0
		var d := Vector2(cos(t), sin(t))
		draw_circle(c + d * 0.44 * u, 0.4 * u, Color("#D98AA0"))
		draw_circle(c + d * 0.86 * u, 0.1 * u, WASHI)
	draw_circle(c, 0.14 * u, Color("#7A3B4D"))


func _wisteria(c: Vector2, u: float) -> void:
	draw_line(_p(c, u, -0.85, -0.8), _p(c, u, 0.85, -0.8), Color("#5A4A3A"), maxf(2.0, 0.05 * u))
	for i in 6:
		var x := -0.7 + 0.28 * i
		var cy := -0.5 + 0.1 * (i % 2) + 0.05 * i
		draw_line(_p(c, u, x, -0.8), _p(c, u, x, cy - 0.25), Color("#5A4A3A"), 1.5)
		_ellipse(_p(c, u, x, cy), 0.12 * u, 0.26 * u, 0.0, Color("#6C5B9E").lerp(Color("#9A8BC4"), i / 5.0))


func _iris(c: Vector2, u: float) -> void:
	var leaf := Color("#5C7F4A")
	_tri(_p(c, u, -0.68, 0.75), _p(c, u, -0.52, 0.75), _p(c, u, -0.6, -0.3), leaf)
	_tri(_p(c, u, -0.08, 0.75), _p(c, u, 0.08, 0.75), _p(c, u, 0.0, -0.85), leaf)
	_tri(_p(c, u, 0.52, 0.75), _p(c, u, 0.68, 0.75), _p(c, u, 0.6, -0.3), leaf)
	_ellipse(_p(c, u, 0, 0.15), 0.4 * u, 0.22 * u, 0.0, Color("#3D4FA0"))


func _peony(c: Vector2, u: float) -> void:
	draw_circle(c, 0.8 * u, Color("#B8344F"))
	draw_circle(c, 0.56 * u, Color("#D0566C"))
	draw_circle(c, 0.32 * u, Color("#E98A9A"))
	draw_circle(c, 0.1 * u, GOLD_LEAF)


func _clover(c: Vector2, u: float) -> void:
	draw_line(_p(c, u, 0, 0.2), _p(c, u, 0, 0.9), Color("#4F6B3A"), maxf(2.0, 0.06 * u))
	var angles := [-PI / 2.0, PI / 6.0, 5.0 * PI / 6.0]
	for t in angles:
		_ellipse(c + Vector2(cos(t), sin(t)) * 0.4 * u, 0.36 * u, 0.26 * u, t, Color("#9C6B3C"))


func _moon(c: Vector2, u: float) -> void:
	draw_circle(_p(c, u, 0.1, -0.25), 0.6 * u, Color("#E3C77A"))
	draw_circle(_p(c, u, 0.42, -0.42), 0.52 * u, WASHI)
	for k in 5:
		var x := -0.7 + 0.35 * k
		draw_line(_p(c, u, x, 0.9), _p(c, u, x - 0.12, 0.45), Color("#6E7F4A"), maxf(2.0, 0.07 * u))


func _chrysanthemum(c: Vector2, u: float) -> void:
	for k in 12:
		var t := TAU * k / 12.0
		var d := Vector2(cos(t), sin(t))
		draw_line(c + d * 0.22 * u, c + d * 0.88 * u, Color("#C98A1E"), maxf(2.0, 0.12 * u))
		draw_circle(c + d * 0.9 * u, maxf(1.5, 0.09 * u), Color("#C98A1E"))
	draw_circle(c, 0.16 * u, Color("#8B5A12"))


func _maple(c: Vector2, u: float) -> void:
	_star(c, 0.92 * u, 0.42 * u, Color("#B5452A"))
	draw_line(_p(c, u, 0, 0.2), _p(c, u, 0, -0.7), Color(WASHI, 0.7), maxf(1.0, 0.05 * u))


func _willow(c: Vector2, u: float) -> void:
	for k in 4:
		var sx := -0.6 + 0.4 * k
		var pts := PackedVector2Array()
		for s in 9:
			var t := s / 8.0
			pts.append(_p(c, u, sx + 0.35 * t * t, -0.9 + 1.8 * t))
		draw_polyline(pts, Color("#3F6E6A"), maxf(1.5, 0.07 * u))


func _paulownia(c: Vector2, u: float) -> void:
	_ellipse(_p(c, u, -0.42, 0.05), 0.2 * u, 0.78 * u, -0.35, Color("#7A6A9A"))
	_ellipse(_p(c, u, 0.42, 0.05), 0.2 * u, 0.78 * u, 0.35, Color("#5C4A7A"))
	_ellipse(_p(c, u, 0, -0.1), 0.24 * u, 0.86 * u, 0.0, Color("#6E5C8E"))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
		queue_redraw()
