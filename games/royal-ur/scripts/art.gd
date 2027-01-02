extends RefCounted
## Every picture in the game is drawn here in code: lapis squares with shell inlay, the
## eight-petal rosette, our own eye, dot, knot and step motifs, the ivory and dark-stone
## discs, and the small four-cornered dice. Nothing is a bitmap.

const P = preload("res://scripts/palette.gd")

## The motif of each square of one side's path (1..14). Rosettes are at 4, 8 and 14.
const MOTIFS := {
	1: "eyes", 2: "steps", 3: "dots", 4: "rosette",
	5: "eyes", 6: "dots", 7: "knot", 8: "rosette", 9: "eyes", 10: "steps", 11: "dots", 12: "eyes",
	13: "knot", 14: "rosette",
}


# --- squares -------------------------------------------------------------------------------

## One lapis square in `r`. `opening` opens the petals of a rosette (0 closed, 1 open). With
## `plain` (High contrast) the ornament fades into the lapis so that only what matters for
## play stays bright: pieces, rosettes and marks.
static func square(ci: CanvasItem, r: Rect2, motif: String, seed_value: int, opening: float = 0.0, plain: bool = false) -> void:
	var s := minf(r.size.x, r.size.y)
	var c := r.get_center()
	_round_rect(ci, Rect2(r.position + Vector2(0, maxf(1.5, s * 0.04)), r.size), s * 0.10, Color(0, 0, 0, 0.45))
	_round_rect(ci, r, s * 0.10, P.LAPIS)
	_round_rect(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.46)), s * 0.10, Color(1, 1, 1, 0.045))
	_flecks(ci, r, seed_value)
	var inset := maxf(2.0, s * 0.065)
	var frame := r.grow(-inset)
	ci.draw_rect(frame, Color(P.SHELL, 0.78), false, maxf(1.0, s * 0.026))
	match motif:
		"rosette":
			rosette(ci, c, s * 0.40, opening)
		"eyes":
			for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				eye(ci, c + d * s * 0.215, s * 0.135)
			_diamond(ci, c, s * 0.075, P.CARNELIAN)
		"dots":
			_diamond(ci, c, s * 0.26, Color(P.SHELL, 0.9))
			_diamond(ci, c, s * 0.19, P.LAPIS_DEEP)
			_diamond(ci, c, s * 0.11, P.CARNELIAN)
			for k in 12:
				var t := float(k % 3) / 3.0
				var edge: int = k / 3
				var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
				var a: Vector2 = corners[edge]
				var b: Vector2 = corners[(edge + 1) % 4]
				ci.draw_circle(c + a.lerp(b, t) * s * 0.31, s * 0.030, P.SHELL, true, -1.0, true)
		"steps":
			var outer := Rect2(c - Vector2.ONE * s * 0.30, Vector2.ONE * s * 0.60)
			ci.draw_rect(outer, P.SHELL, false, maxf(1.0, s * 0.025))
			for k in 4:
				var a := k * PI / 2.0
				var tip := c + Vector2.from_angle(a) * s * 0.06
				var base := c + Vector2.from_angle(a) * s * 0.28
				var side := Vector2.from_angle(a + PI / 2.0) * s * 0.17
				ci.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), P.CARNELIAN if k % 2 == 0 else P.SHELL)
		"knot":
			var k := s * 0.31
			var w := maxf(1.5, s * 0.045)
			for d: float in [-1.0, 0.0, 1.0]:
				var shift := Vector2(d * s * 0.17, 0)
				var span := k * (1.0 - absf(d) * 0.55)
				ci.draw_line(c + shift + Vector2(-span, -span), c + shift + Vector2(span, span), P.SHELL, w, true)
				ci.draw_line(c + shift + Vector2(-span, span), c + shift + Vector2(span, -span), P.SHELL, w, true)
			for d2: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
				_diamond(ci, c + d2 * s * 0.255, s * 0.07, P.CARNELIAN)
			_diamond(ci, c, s * 0.075, P.CARNELIAN)
	if plain and motif != "rosette":
		ci.draw_rect(frame.grow(-maxf(1.0, s * 0.02)), Color(P.LAPIS, 0.72))


## A shell eye with a carnelian pupil.
static func eye(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, P.SHELL, true, -1.0, true)
	ci.draw_circle(c, r * 0.70, P.LAPIS_DEEP, true, -1.0, true)
	ci.draw_circle(c, r * 0.46, P.SHELL, true, -1.0, true)
	ci.draw_circle(c, r * 0.28, P.CARNELIAN, true, -1.0, true)


## Eight petals around a carnelian heart. `bloom` lengthens and turns them.
static func rosette(ci: CanvasItem, c: Vector2, radius: float, bloom_by: float = 0.0) -> void:
	var grow := 1.0 + 0.18 * bloom_by
	var turn := bloom_by * PI / 8.0
	for k in 8:
		_petal(ci, c, turn + k * PI / 4.0, radius * 0.18, radius * grow * (1.0 if k % 2 == 0 else 0.94),
			radius * 0.205 * grow, P.SHELL if k % 2 == 0 else Color("#E2D6B8"), Color(P.LAPIS_DEEP, 0.9), maxf(1.0, radius * 0.045))
	ci.draw_circle(c, radius * 0.30, P.SHELL, true, -1.0, true)
	ci.draw_circle(c, radius * 0.22, P.CARNELIAN, true, -1.0, true)


## The rosette opening around a piece that has just landed on it: eight gold-edged petals
## unfold beyond the square. `open` runs 0..1; `s` is the size of the square.
static func bloom(ci: CanvasItem, c: Vector2, s: float, open: float) -> void:
	if open <= 0.0:
		return
	ci.draw_circle(c, s * (0.52 + 0.30 * open), Color(P.GOLD, 0.20 * open), true, -1.0, true)
	for k in 8:
		var a := open * PI / 8.0 + k * PI / 4.0
		_petal(ci, c, a, s * 0.38, s * (0.44 + 0.34 * open), s * (0.05 + 0.10 * open), Color(P.SHELL, open), Color(P.GOLD, open), maxf(1.5, s * 0.035))
	ci.draw_arc(c, s * 0.40, 0.0, TAU, 48, Color(P.GOLD, open), maxf(2.0, s * 0.055), true)


static func _petal(ci: CanvasItem, c: Vector2, angle: float, r0: float, r1: float, wide: float, fill: Color, edge: Color, line: float) -> void:
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var at := c + dir * lerpf(r0, r1, t)
		var w := wide * pow(sin(PI * clampf(t * 0.90 + 0.04, 0.0, 1.0)), 0.75)
		if i == 8:
			w = wide * 0.25
		left.append(at + side * w)
		right.append(at - side * w)
	right.reverse()
	left.append_array(right)
	ci.draw_colored_polygon(left, fill)
	left.append(left[0])
	ci.draw_polyline(left, edge, line, true)


## The safe mark of the middle rosette: a shell ring with four gold studs.
static func safe_ring(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_arc(c, s * 0.445, 0.0, TAU, 48, Color(P.SHELL, 0.85), maxf(1.5, s * 0.032), true)
	for k in 4:
		ci.draw_circle(c + Vector2.from_angle(k * PI / 2.0) * s * 0.445, s * 0.052, P.GOLD, true, -1.0, true)


# --- pieces --------------------------------------------------------------------------------

## A disc of radius `r`: side 0 is ivory with five dark dots; side 1 is dark stone with five
## ivory dots inside a ring. `lift` raises it off the board (a chosen or moving piece).
static func piece(ci: CanvasItem, c: Vector2, r: float, side: int, lift: float = 0.0, alpha: float = 1.0) -> void:
	var at := c - Vector2(0, lift)
	var fade := func(col: Color) -> Color: return Color(col, col.a * alpha)
	ci.draw_circle(c + Vector2(0, r * 0.18 + lift * 0.3), r * 1.02, fade.call(Color(0, 0, 0, 0.42)), true, -1.0, true)
	var edge := P.IVORY_EDGE if side == 0 else Color("#15110F")
	var body := P.IVORY if side == 0 else P.STONE
	var rim := Color("#FFF9E8") if side == 0 else P.STONE_EDGE
	var dot := P.INK if side == 0 else P.IVORY
	ci.draw_circle(at + Vector2(0, r * 0.10), r, fade.call(edge), true, -1.0, true)
	ci.draw_circle(at, r, fade.call(body), true, -1.0, true)
	ci.draw_arc(at, r * 0.955, 0.0, TAU, 40, fade.call(rim), maxf(1.2, r * 0.085), true)
	if side == 1:
		ci.draw_arc(at, r * 0.70, 0.0, TAU, 40, fade.call(P.IVORY), maxf(1.2, r * 0.095), true)
	var spread := r * (0.34 if side == 1 else 0.42)
	ci.draw_circle(at, r * 0.125, fade.call(dot), true, -1.0, true)
	for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		ci.draw_circle(at + d * spread * 0.82, r * 0.125, fade.call(dot), true, -1.0, true)


## A ring that says "this can be touched": gold with a dark edge, so it reads on lapis and ivory.
static func ring(ci: CanvasItem, c: Vector2, r: float, width: float, colour: Color = P.GOLD) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 48, Color(0, 0, 0, 0.65), width + 2.5, true)
	ci.draw_arc(c, r, 0.0, TAU, 48, colour, width, true)


## A dashed ring, for the place a piece would land.
static func dashes(ci: CanvasItem, c: Vector2, r: float, width: float) -> void:
	for k in 12:
		var a := k * TAU / 12.0
		ci.draw_arc(c, r, a, a + TAU / 20.0, 6, Color(0, 0, 0, 0.7), width + 2.5, true)
		ci.draw_arc(c, r, a, a + TAU / 20.0, 6, P.GOLD, width, true)


# --- dice ----------------------------------------------------------------------------------

## A four-cornered die seen from above, `size` wide. A marked tip pointing up shows a white
## point; an unmarked one does not. `turn` rotates it while it tumbles.
static func die(ci: CanvasItem, c: Vector2, size: float, marked: bool, turn: float = 0.0) -> void:
	var radius := size * 0.57
	var centre := c + Vector2(0, size * 0.06)
	var v := PackedVector2Array()
	for k in 3:
		v.append(centre + Vector2.from_angle(turn - PI / 2.0 + k * TAU / 3.0) * radius)
	var shadow := PackedVector2Array()
	for p in v:
		shadow.append(p + Vector2(0, size * 0.09))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.5))
	var tones := [Color("#33518F"), Color("#14254B"), Color("#223A6E")]
	for k in 3:
		ci.draw_colored_polygon(PackedVector2Array([centre, v[k], v[(k + 1) % 3]]), tones[k])
	var edge := maxf(1.2, size * 0.045)
	for k in 3:
		ci.draw_line(centre, v[k], Color(P.SHELL, 0.55), edge * 0.8, true)
		ci.draw_line(v[k], v[(k + 1) % 3], P.SHELL, edge, true)
	if marked:
		ci.draw_circle(centre, size * 0.155, Color("#0A0F22"), true, -1.0, true)
		ci.draw_circle(centre, size * 0.120, Color.WHITE, true, -1.0, true)


## A die not yet thrown: a faint outline.
static func die_rest(ci: CanvasItem, c: Vector2, size: float) -> void:
	var radius := size * 0.57
	var centre := c + Vector2(0, size * 0.06)
	var v := PackedVector2Array()
	for k in 3:
		v.append(centre + Vector2.from_angle(-PI / 2.0 + k * TAU / 3.0) * radius)
	ci.draw_colored_polygon(v, Color("#17203D"))
	for k in 3:
		ci.draw_line(centre, v[k], Color(P.SHELL_SOFT, 0.35), 1.2, true)
		ci.draw_line(v[k], v[(k + 1) % 3], Color(P.SHELL_SOFT, 0.75), 1.4, true)


# --- small marks ----------------------------------------------------------------------------

## Sixteen dots, `hit` of them filled red with a dark heart, the rest open, in one row that
## fits the given rectangle; right to left where the language is read that way.
static func sixteen(ci: CanvasItem, r: Rect2, hit: int, from_right: bool = false) -> void:
	var step := r.size.x / 16.0
	var rad := minf(step * 0.40, r.size.y * 0.45)
	for i in 16:
		var at := 15 - i if from_right else i
		var c := Vector2(r.position.x + step * (at + 0.5), r.get_center().y)
		if i < hit:
			ci.draw_circle(c, rad, P.CARNELIAN_SOFT, true, -1.0, true)
			ci.draw_circle(c, rad * 0.38, Color("#5A150A"), true, -1.0, true)
		else:
			ci.draw_arc(c, rad * 0.86, 0.0, TAU, 20, P.SHELL_SOFT, maxf(1.2, rad * 0.24), true)


static func _diamond(ci: CanvasItem, c: Vector2, r: float, colour: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), colour)


## Pyrite flecks, the same for the same square every time.
static func _flecks(ci: CanvasItem, r: Rect2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2600 + seed_value * 977
	for i in 14:
		var at := r.position + Vector2(rng.randf_range(0.10, 0.90), rng.randf_range(0.10, 0.90)) * r.size
		ci.draw_circle(at, rng.randf_range(0.5, 1.3), Color(P.GOLD, rng.randf_range(0.18, 0.55)))


static func _round_rect(ci: CanvasItem, r: Rect2, radius: float, colour: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	ci.draw_style_box(box, r)
