extends Button
## A drawn domino that is still a real Button (focus, keyboard, accessibility, hit-testing).
## Pips are original vector circles; the name is exposed for screen readers. State is
## shown by shape as well as colour: a playable tile is raised with a gold edge, a chosen
## tile is raised higher with a thicker edge, a hinted tile also wears a marker above it,
## and the last tile played has a gold bar under it.
##
## `look` keys: ivory, thick, ink, back, back_ink, gold, edge, veil.

const PIPS := {
	0: [],
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.27, 0.27), Vector2(0.73, 0.73)],
	3: [Vector2(0.27, 0.27), Vector2(0.5, 0.5), Vector2(0.73, 0.73)],
	4: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	5: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.5, 0.5), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	6: [Vector2(0.27, 0.25), Vector2(0.73, 0.25), Vector2(0.27, 0.5), Vector2(0.73, 0.5), Vector2(0.27, 0.75), Vector2(0.73, 0.75)],
}

var a := 0  # first half: left, or top when vertical
var b := 0
var vertical := true
var face_down := false:
	set(v):
		face_down = v
		queue_redraw()
var lit := false:
	set(v):
		lit = v
		queue_redraw()
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()
var hinted := false:
	set(v):
		hinted = v
		queue_redraw()
var last := false:
	set(v):
		last = v
		queue_redraw()
var dimmed := false:
	set(v):
		dimmed = v
		queue_redraw()
var look: Dictionary = {}


func setup(l: Dictionary, first: int = 0, second: int = 0) -> void:
	look = l
	a = first
	b = second
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	queue_redraw()


func set_pips(first: int, second: int) -> void:
	a = first
	b = second
	queue_redraw()


## Static, display-only tile (chain, sheets, icons): ignores taps and focus.
func make_inert() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Painter shared by tiles, the boneyard stack and icons. `r` is the flat tile rectangle.
static func paint(ci: CanvasItem, r: Rect2, first: int, second: int, is_vertical: bool, down: bool,
		lk: Dictionary, edge: Color, edge_w: int) -> void:
	var rad := int(clampf(minf(r.size.x, r.size.y) * 0.16, 3.0, 12.0))
	var thick := StyleBoxFlat.new()
	thick.bg_color = lk.get("thick", Color("#BDB08C")) if not down else Color(lk.get("back", Color("#0F1D18")).darkened(0.35))
	thick.set_corner_radius_all(rad)
	thick.anti_aliasing = true
	ci.draw_style_box(thick, Rect2(r.position + Vector2(0, 3), r.size))
	var sb := StyleBoxFlat.new()
	sb.bg_color = lk.get("ivory", Color("#F6EDD6")) if not down else lk.get("back", Color("#0F1D18"))
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	sb.border_color = edge
	sb.set_border_width_all(edge_w)
	ci.draw_style_box(sb, r)
	var mid := r.get_center()
	var gold: Color = lk.get("gold", Color("#C9892B"))
	var spine: Color = Color(lk.get("ink", Color("#1B1F1D")), 0.30) if not down else Color(lk.get("back_ink", Color("#C9892B")), 0.7)
	var lw := maxf(1.5, minf(r.size.x, r.size.y) * 0.03)
	var inset := rad * 0.8
	if is_vertical:
		ci.draw_line(Vector2(r.position.x + inset, mid.y), Vector2(r.end.x - inset, mid.y), spine, lw, true)
	else:
		ci.draw_line(Vector2(mid.x, r.position.y + inset), Vector2(mid.x, r.end.y - inset), spine, lw, true)
	ci.draw_circle(mid, maxf(2.0, minf(r.size.x, r.size.y) * 0.05), gold if down else lk.get("stud", Color("#8A5A12")))
	if down:
		return
	var halves: Array = []
	if is_vertical:
		halves = [Rect2(r.position, Vector2(r.size.x, r.size.y / 2.0)), Rect2(Vector2(r.position.x, mid.y), Vector2(r.size.x, r.size.y / 2.0))]
	else:
		halves = [Rect2(r.position, Vector2(r.size.x / 2.0, r.size.y)), Rect2(Vector2(mid.x, r.position.y), Vector2(r.size.x / 2.0, r.size.y))]
	var counts := [first, second]
	for i in 2:
		_pips(ci, halves[i], counts[i], is_vertical, lk)


static func _pips(ci: CanvasItem, half: Rect2, n: int, is_vertical: bool, lk: Dictionary) -> void:
	var ink: Color = lk.get("ink", Color("#1B1F1D"))
	var pad := minf(half.size.x, half.size.y) * 0.1
	var inner := half.grow(-pad)
	var rad := maxf(2.0, minf(half.size.x, half.size.y) * 0.105)
	for p in PIPS[clampi(n, 0, 6)]:
		var q: Vector2 = p if is_vertical else Vector2(p.y, p.x)
		var pos := inner.position + Vector2(q.x * inner.size.x, q.y * inner.size.y)
		ci.draw_circle(pos, rad, ink)
		ci.draw_circle(pos + Vector2(-rad * 0.28, -rad * 0.28), rad * 0.34, Color(1, 1, 1, 0.2))


func _draw() -> void:
	var gold: Color = look.get("gold", Color("#C9892B"))
	var lift := 0.0
	var w := 1
	var edge: Color = look.get("edge", Color(0, 0, 0, 0.35))
	if chosen:
		lift = -14.0
		w = 4
		edge = gold
	elif hinted:
		lift = -10.0
		w = 4
		edge = gold
	elif lit:
		lift = -7.0
		w = 3
		edge = gold
	var ground := Rect2(Vector2(0, 3), size)
	if lift < 0.0:
		ground = Rect2(Vector2(size.x * 0.08, 4), Vector2(size.x * 0.84, size.y))
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.30 if lift < 0.0 else 0.20)
	sh.set_corner_radius_all(int(clampf(minf(size.x, size.y) * 0.16, 3.0, 12.0)))
	sh.expand_margin_left = 1.0
	sh.expand_margin_right = 1.0
	sh.expand_margin_bottom = 2.0 if lift < 0.0 else 0.0
	draw_style_box(sh, ground)
	var r := Rect2(Vector2(0, lift), size)
	if has_focus():
		edge = look.get("ink", Color("#1B1F1D"))
		w = 3
	paint(self, r, a, b, vertical, face_down, look, edge, w)
	if hinted:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = gold
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(int(clampf(minf(size.x, size.y) * 0.16, 3.0, 12.0)) + 4)
		ring.expand_margin_left = 5.0
		ring.expand_margin_right = 5.0
		ring.expand_margin_top = 5.0
		ring.expand_margin_bottom = 5.0
		draw_style_box(ring, r)
		var cx := size.x / 2.0
		var tri := PackedVector2Array([Vector2(cx - 9, lift - 19), Vector2(cx + 9, lift - 19), Vector2(cx, lift - 8)])
		draw_colored_polygon(tri, gold)
	if last:
		var bar := StyleBoxFlat.new()
		bar.bg_color = gold
		bar.set_corner_radius_all(2)
		draw_style_box(bar, Rect2(Vector2(size.x * 0.18, size.y + 6.0), Vector2(size.x * 0.64, 4.0)))
	if dimmed:
		var veil := StyleBoxFlat.new()
		veil.bg_color = look.get("veil", Color(0.08, 0.13, 0.11, 0.30))
		veil.set_corner_radius_all(int(clampf(minf(size.x, size.y) * 0.16, 3.0, 12.0)))
		draw_style_box(veil, r)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
		queue_redraw()
