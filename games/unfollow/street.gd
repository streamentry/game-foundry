extends RefCounted
## Hand-drawn procedural 2D art with depth cues. No third-party assets.
const INK := Color("#18272e")
const PAPER := Color("#f4e8d0")
const CORAL := Color("#ff7b91")
const SAGE := Color("#b9d8aa")
const CYAN := Color("#8edadd")

static func quad(canvas: Node2D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([a, b, c, d]), color)

static func ground(canvas: Node2D, warmth: float, arrivals: PackedInt32Array, time: float) -> void:
	var sidewalk := Color("#343c4c").lerp(Color("#8c856b"), warmth * 0.65)
	var road := Color("#202e3e").lerp(Color("#586358"), warmth * 0.65)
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
	# Wet asphalt: restrained reflected shop lights, not a repetitive grid.
	for i in 36:
		var x := 134.0 + float((i * 89) % 434)
		var y := 194.0 + float((i * 131) % 886)
		var reflection := Color("#e88bab") if i % 3 == 0 else Color("#84c9d0")
		reflection = reflection.lerp(Color("#e6c68d"), warmth)
		reflection.a = 0.06
		canvas.draw_rect(Rect2(x, y, 5 + i % 11, 24 + i % 19), reflection)
	# Narrow shophouses, awnings and extruded roof edges.
	for i in 4:
		var y := 175.0 + float(i) * 224.0
		building(canvas, Rect2(-18, y, 102, 130), Color("#52666a").lerp(Color("#7f6b66"), float(i % 2)), i % 2 == 0, true)
		building(canvas, Rect2(636, y + 54.0, 104, 130), Color("#52615e").lerp(Color("#6a575d"), float(i % 2)), i % 2 == 1, false)
	# Bangkok street identity: parked tuk-tuks, noodle stands, lamps and planters.
	tuktuk(canvas, Vector2(88, 590), false)
	tuktuk(canvas, Vector2(632, 750), true)
	market_stall(canvas, Vector2(72, 340), "TEA", warmth)
	market_stall(canvas, Vector2(648, 534), "NOODLES", warmth)
	market_stall(canvas, Vector2(70, 782), "FLOWERS", warmth)
	market_stall(canvas, Vector2(647, 1017), "FRUIT", warmth)
	var anchors: Array[Vector2] = [Vector2(83, 410), Vector2(637, 390), Vector2(82, 885), Vector2(638, 910)]
	for j in anchors.size():
		var p := anchors[j]
		var gathered := arrivals[j] if j < arrivals.size() else 0
		canvas.draw_circle(p, 39.0, Color("#344b43"))
		canvas.draw_circle(p, 35.0, Color("#6c8069"))
		canvas.draw_rect(Rect2(p.x - 28, p.y + 13, 56, 9), Color("#b8a17c"))
		canvas.draw_line(p + Vector2(-18, 22), p + Vector2(-18, 29), INK, 3)
		canvas.draw_line(p + Vector2(18, 22), p + Vector2(18, 29), INK, 3)
		canvas.draw_circle(p + Vector2(-22, -14), 14.0, Color("#38594b"))
		canvas.draw_circle(p + Vector2(-20, -18), 11.0, Color("#729477"))
		if gathered > 0:
			var glow := minf(0.24, float(gathered) * 0.025)
			canvas.draw_circle(p, 44.0, Color(1.0, 0.86, 0.56, glow))
			for k in mini(gathered, 7):
				var a := float(k) * TAU / 7.0
				var flower := p + Vector2.from_angle(a) * 30.0
				canvas.draw_circle(flower, 3.0, Color("#f6d49c"))
	# Overhead strings of market lamps. Fine cables remain on sidewalks.
	for k in 5:
		var y := 213.0 + float(k) * 199.0
		canvas.draw_line(Vector2(0, y), Vector2(111, y + 12), Color("#20242c"), 2, true)
		canvas.draw_line(Vector2(609, y + 10), Vector2(720, y), Color("#20242c"), 2, true)
		for x in [36, 83, 637, 684]:
			var p := Vector2(x, y + 9)
			canvas.draw_circle(p, 10, Color(1.0, 0.73, 0.36, 0.11 + warmth * 0.09))
			canvas.draw_circle(p, 3.5, Color("#f6cd8f"))
	if time > 0.0:
		for k in 8:
			var p := Vector2(132.0 + float((k * 113) % 450), 180.0 + fmod(float(k * 173) + time * 11.0, 920.0))
			canvas.draw_line(p, p + Vector2(-3, 9), Color(0.7, 0.84, 0.9, 0.15), 1.0, true)
	# City light reflected on wet pavement.
	for i in 6:
		var y := 250.0 + float(i) * 140.0
		canvas.draw_rect(Rect2(126, y, 12, 55), Color(1.0, 0.45, 0.55, 0.055 * (1.0 - warmth)))
		canvas.draw_rect(Rect2(584, y + 40, 11, 60), Color(0.43, 0.85, 0.9, 0.06 * (1.0 - warmth)))

static func tuktuk(canvas: Node2D, p: Vector2, reverse: bool) -> void:
	var flip := -1.0 if reverse else 1.0
	canvas.draw_set_transform(p, 0.0, Vector2(flip, 1.0))
	canvas.draw_rect(Rect2(-24, -33, 47, 68), Color(0, 0, 0, 0.24))
	for x in [-17, 17]:
		canvas.draw_rect(Rect2(x - 5, 14, 10, 20), INK)
	canvas.draw_rect(Rect2(-6, -37, 12, 17), INK)
	canvas.draw_rect(Rect2(-18, -26, 36, 53), Color("#357c88"))
	canvas.draw_rect(Rect2(-14, -17, 28, 12), Color("#a9d5d1"))
	canvas.draw_rect(Rect2(-22, -4, 44, 34), Color("#d7ae59"))
	canvas.draw_rect(Rect2(-22, -4, 44, 8), Color("#f6d88b"))
	canvas.draw_rect(Rect2(-14, 7, 28, 16), Color("#40576d"))
	canvas.draw_circle(Vector2(0, -31), 5, PAPER)
	canvas.draw_set_transform(Vector2.ZERO)

static func market_stall(canvas: Node2D, p: Vector2, label: String, warmth: float) -> void:
	canvas.draw_rect(Rect2(p - Vector2(30, 23), Vector2(60, 48)), Color(0, 0, 0, 0.24))
	canvas.draw_rect(Rect2(p - Vector2(27, 24), Vector2(54, 43)), Color("#896c51"))
	canvas.draw_rect(Rect2(p - Vector2(30, 35), Vector2(60, 22)), Color("#d5b071"))
	for k in 4:
		canvas.draw_rect(Rect2(p + Vector2(-30 + k * 15, -35), Vector2(7, 22)), Color("#b6606c"))
	canvas.draw_rect(Rect2(p - Vector2(25, 12), Vector2(50, 14)), Color("#24303b"))
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, p + Vector2(-23, -1), label, HORIZONTAL_ALIGNMENT_CENTER, 46, 9, PAPER)
	for k in 4:
		canvas.draw_circle(p + Vector2(-17 + k * 11, 11), 4, Color("#d8c98b").lerp(SAGE, float(k % 2)))
	canvas.draw_circle(p + Vector2(0, -8), 31, Color(1.0, 0.75, 0.38, 0.035 + warmth * 0.05))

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

static func person(canvas: Node2D, p: Vector2, state: int, index: int, walker: bool = false, motion_time: float = 0.0) -> void:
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
	var stride := sin(motion_time * 13.0 + float(index % 5)) * 3.6 if motion_time > 0.0 else 0.0
	canvas.draw_line(Vector2(-3, -3), Vector2(-4, 4 + stride), INK, 3, true)
	canvas.draw_line(Vector2(3, -3), Vector2(4, 4 - stride), INK, 3, true)
	quad(canvas, Vector2(-5, -18), Vector2(5, -18), Vector2(7, -3), Vector2(-7, -3), coat)
	canvas.draw_circle(Vector2(0, -22), 5.2, Color("#dbb798").lerp(Color("#9d7156"), float(index % 6) * 0.09))
	canvas.draw_arc(Vector2(0, -23), 5.0, PI, TAU, 10, INK, 2, true)
	if state == 0 and not walker:
		canvas.draw_rect(Rect2(6, -16, 7, 10), INK)
		canvas.draw_rect(Rect2(7, -15, 5, 7), Color("#fff3ce"))
	elif walker:
		canvas.draw_line(Vector2(-5, -18), Vector2(5, -4), Color("#778975"), 2.4, true)
		canvas.draw_circle(Vector2(-7, -7), 4, Color("#92846c"))
		canvas.draw_arc(Vector2(0, -10), 17.0, 0, TAU, 24, Color(0.96, 0.91, 0.78, 0.65), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)
