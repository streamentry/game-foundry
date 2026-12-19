extends RefCounted
## Drawn pieces for Backgammon Table: checkers, count badges, landing diamonds, hint
## stars, and the small icon and illustration controls the help sheet uses. Everything
## is drawn from the host's `look` Dictionary, never from fonts or image files.
##
## Your checkers are SOLID bone discs. The computer's are RINGED ebony discs. A lit
## landing spot is a gold DIAMOND and the hint is a gold STAR, so no state is colour alone.

const Display = preload("res://scripts/kit/display.gd")


static func checker(ci: CanvasItem, c: Vector2, r: float, side: int, look: Dictionary) -> void:
	var hc: bool = Display.high_contrast
	ci.draw_circle(c + Vector2(0, 2.5), r, Color(0, 0, 0, 0.38), true, -1.0, true)
	if side == 0:
		ci.draw_circle(c, r, look["bone"], true, -1.0, true)
		ci.draw_arc(c, r - 0.8, 0.0, TAU, 40, look["bone_edge"], 2.5 if hc else 1.6, true)
		ci.draw_circle(c + Vector2(-r * 0.26, -r * 0.28), r * 0.3, Color(1, 1, 1, 0.3), true, -1.0, true)
	else:
		ci.draw_circle(c, r, look["ebony"], true, -1.0, true)
		ci.draw_arc(c, r * 0.6, 0.0, TAU, 40, look["ring"], 4.0 if hc else 3.0, true)
		ci.draw_arc(c, r - 0.8, 0.0, TAU, 40, look["ring"].darkened(0.25), 1.6, true)


static func badge(ci: CanvasItem, c: Vector2, n: int, look: Dictionary, size: int = 18) -> void:
	var f: Font = look["font"]
	var txt := str(n)
	var w: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rr: float = maxf(12.0, w / 2.0 + 6.0)
	ci.draw_circle(c, rr + 1.5, look["ink"], true, -1.0, true)
	ci.draw_circle(c, rr, look["gold"], true, -1.0, true)
	ci.draw_string(f, c + Vector2(-w / 2.0, size * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, look["ink"])


static func diamond(ci: CanvasItem, c: Vector2, r: float, look: Dictionary) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, look["gold"])
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, look["ink"], 2.0, true)


static func star(ci: CanvasItem, c: Vector2, r: float, look: Dictionary) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a: float = -PI / 2.0 + i * PI / 4.0
		var rad: float = r if i % 2 == 0 else r * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	ci.draw_colored_polygon(pts, look["gold"])
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, look["ink"], 2.0, true)


## A small ringed dot: a computer checker stood here before it moved. Static, no colour alone.
static func ring_dot(ci: CanvasItem, c: Vector2, r: float, look: Dictionary) -> void:
	ci.draw_circle(c, r + 1.5, look["ink"], true, -1.0, true)
	ci.draw_circle(c, r, look["ring"], true, -1.0, true)
	ci.draw_circle(c, r * 0.45, look["ink"], true, -1.0, true)


## A triangle: base on the side `from_left` says, tip toward the other side.
static func wedge(r: Rect2, from_left: bool) -> PackedVector2Array:
	var m := 2.0
	if from_left:
		return PackedVector2Array([Vector2(r.position.x, r.position.y + m), Vector2(r.position.x, r.end.y - m),
			Vector2(r.end.x, r.position.y + r.size.y / 2.0)])
	return PackedVector2Array([Vector2(r.end.x, r.position.y + m), Vector2(r.end.x, r.end.y - m),
		Vector2(r.position.x, r.position.y + r.size.y / 2.0)])


## Draws the wedge outline as a closed line.
static func outline(ci: CanvasItem, poly: PackedVector2Array, color: Color, width: float) -> void:
	var loop := poly.duplicate()
	loop.append(poly[0])
	ci.draw_polyline(loop, color, width, true)


## Flat checkers stacked in a tray: `n` bars growing up (dir -1) or down (dir 1) from `start`.
static func tray_stack(ci: CanvasItem, start: Vector2, w: float, n: int, side: int, look: Dictionary, dir: int) -> void:
	for i in n:
		var y: float = start.y + dir * i * 6.0
		var r := Rect2(start.x - w / 2.0, y - (5.0 if dir < 0 else 0.0), w, 5.0)
		if side == 0:
			ci.draw_rect(r, look["bone"])
			ci.draw_rect(r, look["bone_edge"], false, 1.0)
		else:
			ci.draw_rect(r, look["ebony"])
			ci.draw_rect(Rect2(r.position + Vector2(3, 1.5), r.size - Vector2(6, 3)), look["ring"], false, 1.0)


# ── small controls for the help sheet ───────────────────────────────────────
class Icon extends Control:
	## One mark from the board, drawn at icon size. kinds: you, cpu, many, lifted, target, star, trail, bar, tray.
	var kind := "you"
	var look: Dictionary = {}

	func setup(k: String, l: Dictionary) -> void:
		kind = k
		look = l
		custom_minimum_size = Vector2(60, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := 15.0
		match kind:
			"you":
				var p := load("res://scripts/pieces.gd")
				p.checker(self, c, r, 0, look)
			"cpu":
				var p2 := load("res://scripts/pieces.gd")
				p2.checker(self, c, r, 1, look)
			"many":
				var p3 := load("res://scripts/pieces.gd")
				p3.checker(self, c, r, 0, look)
				p3.badge(self, c, 7, look, 18)
			"lifted":
				var p4 := load("res://scripts/pieces.gd")
				p4.checker(self, c + Vector2(0, -3), r, 0, look)
				draw_arc(c + Vector2(0, -3), r + 4, 0.0, TAU, 40, look["gold"], 3.0, true)
			"target":
				var p5 := load("res://scripts/pieces.gd")
				var poly: PackedVector2Array = p5.wedge(Rect2(Vector2(3, 6), size - Vector2(6, 12)), true)
				draw_colored_polygon(poly, look["teal"])
				p5.outline(self, poly, look["gold"], 3.0)
				p5.diamond(self, Vector2(size.x * 0.56, c.y), 9.0, look)
			"star":
				var p6 := load("res://scripts/pieces.gd")
				p6.checker(self, c, r, 0, look)
				p6.star(self, c, 11.0, look)
			"bar":
				var p7 := load("res://scripts/pieces.gd")
				draw_rect(Rect2(Vector2(size.x / 2.0 - 15, 2), Vector2(30, size.y - 4)), look["bar"])
				draw_rect(Rect2(Vector2(size.x / 2.0 - 15, 2), Vector2(30, size.y - 4)), look["tray_edge"], false, 2.0)
				p7.checker(self, Vector2(c.x, c.y - 9), 11.0, 1, look)
				p7.checker(self, Vector2(c.x, c.y + 9), 11.0, 0, look)
			"trail":
				var p9 := load("res://scripts/pieces.gd")
				var poly2: PackedVector2Array = p9.wedge(Rect2(Vector2(3, 6), size - Vector2(6, 12)), true)
				draw_colored_polygon(poly2, look["teal"])
				p9.ring_dot(self, Vector2(11.0, 14.0), 4.5, look)
				p9.diamond(self, Vector2(11.0, size.y - 14.0), 5.0, look)
			"tray":
				var p8 := load("res://scripts/pieces.gd")
				draw_rect(Rect2(Vector2(size.x / 2.0 - 18, 2), Vector2(36, size.y - 4)), look["tray"])
				draw_rect(Rect2(Vector2(size.x / 2.0 - 18, 2), Vector2(36, size.y - 4)), look["tray_edge"], false, 2.0)
				p8.tray_stack(self, Vector2(c.x, size.y - 8), 28.0, 5, 0, look, -1)


class Mini extends Control:
	## A small slice of board for the help steps: one wedge with checkers and an optional mark.
	## spec: {side, n, color, mark: none|target|block|hit}
	var spec: Dictionary = {}
	var look: Dictionary = {}

	func setup(s: Dictionary, l: Dictionary) -> void:
		spec = s
		look = l
		custom_minimum_size = Vector2(112, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var p := load("res://scripts/pieces.gd")
		var poly: PackedVector2Array = p.wedge(Rect2(Vector2.ZERO, size), true)
		draw_colored_polygon(poly, spec.get("color", look["teal"]))
		var n: int = spec.get("n", 1)
		for i in n:
			p.checker(self, Vector2(18 + i * 22, size.y / 2.0), 16.0, int(spec.get("side", 0)), look)
		var mark: String = spec.get("mark", "none")
		if mark == "target":
			p.outline(self, poly, look["gold"], 3.0)
			p.diamond(self, Vector2(18 + n * 22 + 14, size.y / 2.0), 9.0, look)
		elif mark == "block":
			draw_line(Vector2(size.x - 34, 6), Vector2(size.x - 8, size.y - 6), look["gold"], 4.0, true)
			draw_line(Vector2(size.x - 8, 6), Vector2(size.x - 34, size.y - 6), look["gold"], 4.0, true)


class Tray extends Control:
	## Borne-off checkers in a tray with the count beside them.
	var n := 15
	var look: Dictionary = {}

	func setup(count: int, l: Dictionary) -> void:
		n = count
		look = l
		custom_minimum_size = Vector2(120, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var p := load("res://scripts/pieces.gd")
		draw_rect(Rect2(Vector2(0, 2), Vector2(44, size.y - 4)), look["tray"])
		draw_rect(Rect2(Vector2(0, 2), Vector2(44, size.y - 4)), look["tray_edge"], false, 2.0)
		p.tray_stack(self, Vector2(22, size.y - 6), 34.0, mini(n, 7), 0, look, -1)
		var f: Font = look["font"]
		draw_string(f, Vector2(54, size.y / 2.0 + 8), "15", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, look["help_ink"])
