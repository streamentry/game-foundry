extends RefCounted
## Hand-drawn procedural 2D art with depth cues. No third-party assets.
const INK := Color("#18272e")
const PAPER := Color("#f4e8d0")
const CORAL := Color("#ff7b91")
const SAGE := Color("#b9d8aa")
const CYAN := Color("#8edadd")

static func quad(canvas: Node2D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([a, b, c, d]), color)

static func ground(canvas: Node2D, warmth: float) -> void:
	var sidewalk := Color("#39484a").lerp(Color("#697467"), warmth * 0.55)
	var road := Color("#29383e").lerp(Color("#536155"), warmth * 0.45)
	canvas.draw_rect(Rect2(0, 0, 720, 1280), INK)
	canvas.draw_rect(Rect2(0, 168, 720, 938), sidewalk)
	canvas.draw_rect(Rect2(120, 168, 480, 938), road)
	for x in [110, 600]:
		canvas.draw_line(Vector2(x, 168), Vector2(x, 1106), Color("#b4a28a"), 4)
	for y in range(200, 1100, 48):
		canvas.draw_line(Vector2(356, y), Vector2(356, y + 22), Color("#68716b"), 2)
	for y in [340, 960]:
		for x in range(142, 590, 44):
			canvas.draw_rect(Rect2(x, y, 23, 10), Color("#919689"))
	for y in range(205, 1080, 30):
		for x in [100, 620]:
			canvas.draw_line(Vector2(x - 7, y), Vector2(x + 7, y), Color("#4b5a56"), 1)
	# Narrow buildings, fabric canopies and balconies, with shadows and extruded roof edges.
	for i in 4:
		var y := 175.0 + float(i) * 224.0
		building(canvas, Rect2(-18, y, 102, 130), Color("#52666a").lerp(Color("#7f6b66"), float(i % 2)), i % 2 == 0, true)
		building(canvas, Rect2(636, y + 54.0, 104, 130), Color("#52615e").lerp(Color("#6a575d"), float(i % 2)), i % 2 == 1, false)
	for p in [Vector2(83, 410), Vector2(637, 390), Vector2(82, 885), Vector2(638, 910)]:
		canvas.draw_circle(p, 39.0, Color("#344b43"))
		canvas.draw_circle(p, 35.0, Color("#6c8069"))
		canvas.draw_rect(Rect2(p.x - 28, p.y + 13, 56, 9), Color("#b8a17c"))
		canvas.draw_line(p + Vector2(-18, 22), p + Vector2(-18, 29), INK, 3)
		canvas.draw_line(p + Vector2(18, 22), p + Vector2(18, 29), INK, 3)
		canvas.draw_circle(p + Vector2(-22, -14), 14.0, Color("#38594b"))
		canvas.draw_circle(p + Vector2(-20, -18), 11.0, Color("#729477"))
	# City light reflected on wet pavement.
	for i in 6:
		var y := 250.0 + float(i) * 140.0
		canvas.draw_rect(Rect2(126, y, 12, 55), Color(1.0, 0.45, 0.55, 0.055 * (1.0 - warmth)))
		canvas.draw_rect(Rect2(584, y + 40, 11, 60), Color(0.43, 0.85, 0.9, 0.06 * (1.0 - warmth)))

static func building(canvas: Node2D, rect: Rect2, color: Color, stripe: bool, left: bool) -> void:
	var a := rect.position
	var b := a + Vector2(rect.size.x, 0)
	var c := a + rect.size
	var d := a + Vector2(0, rect.size.y)
	var offset := Vector2(15 if left else -15, -22)
	canvas.draw_rect(Rect2(a + Vector2(7, 10), rect.size), Color(0, 0, 0, 0.18))
	quad(canvas, a, b, b + offset, a + offset, color.lightened(0.16))
	quad(canvas, b, c, c + offset, b + offset, color.darkened(0.24))
	canvas.draw_rect(rect, color)
	canvas.draw_line(a + Vector2(0, 46), b + Vector2(0, 46), color.darkened(0.35), 3)
	for i in 2:
		var window := a + Vector2(22 + i * 39, 16)
		canvas.draw_rect(Rect2(window, Vector2(21, 24)), INK)
		canvas.draw_rect(Rect2(window + Vector2(3, 3), Vector2(15, 12)), Color("#a0b1a2"))
	var awning := Color("#c47476") if stripe else Color("#a5b38a")
	canvas.draw_rect(Rect2(a + Vector2(0, 77), Vector2(rect.size.x, 23)), awning)
	for i in 5:
		canvas.draw_rect(Rect2(a + Vector2(i * 20, 77), Vector2(8, 23)), awning.lightened(0.22))
	canvas.draw_rect(Rect2(a + Vector2(22, 103), Vector2(56, 27)), INK)

static func person(canvas: Node2D, p: Vector2, state: int, index: int, walker: bool = false) -> void:
	var coat := CORAL if state == 0 else CYAN if state == 1 else SAGE
	if walker:
		coat = PAPER
	else:
		coat = coat.lerp(Color("#d6ba9a"), float(index % 5) * 0.06)
	var s := 1.25 if walker else 1.0
	var shadow := Color(0, 0, 0, 0.24)
	canvas.draw_set_transform(p, 0.0, Vector2(s, s * 0.45))
	canvas.draw_circle(Vector2(0, 5), 10.0, shadow)
	canvas.draw_set_transform(p, 0.0, Vector2(s, s))
	canvas.draw_line(Vector2(-3, -3), Vector2(-4, 4), INK, 3, true)
	canvas.draw_line(Vector2(3, -3), Vector2(4, 4), INK, 3, true)
	quad(canvas, Vector2(-5, -18), Vector2(5, -18), Vector2(7, -3), Vector2(-7, -3), coat)
	canvas.draw_circle(Vector2(0, -22), 5.2, Color("#dbb798"))
	canvas.draw_arc(Vector2(0, -23), 5.0, PI, TAU, 10, INK, 2, true)
	if state == 0 and not walker:
		canvas.draw_rect(Rect2(6, -16, 7, 10), INK)
		canvas.draw_rect(Rect2(7, -15, 5, 7), Color("#fff3ce"))
	elif walker:
		canvas.draw_arc(Vector2(0, -10), 17.0, 0, TAU, 24, Color(0.96, 0.91, 0.78, 0.65), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)
