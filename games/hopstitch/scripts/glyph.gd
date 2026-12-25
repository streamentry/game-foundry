extends RefCounted
## Drawn icons for the keys, as white textures the theme tints. No font is needed.

const PX := 24
## Strokes on a 24 x 24 grid.
const LINES := {
	"menu": [[Vector2(4, 7), Vector2(20, 7)], [Vector2(4, 12), Vector2(20, 12)], [Vector2(4, 17), Vector2(20, 17)]],
	"undo": [[Vector2(9, 4), Vector2(4, 9)], [Vector2(4, 9), Vector2(9, 14)], [Vector2(4, 9), Vector2(14, 9)],
		[Vector2(14, 9), Vector2(18, 11)], [Vector2(18, 11), Vector2(19.5, 14.5)], [Vector2(19.5, 14.5), Vector2(18, 18)], [Vector2(18, 18), Vector2(14, 20)], [Vector2(14, 20), Vector2(9, 20)]],
	# A needle with its thread.
	"hint": [[Vector2(20, 3), Vector2(10, 13)], [Vector2(20, 3), Vector2(17.2, 8.2)], [Vector2(20, 3), Vector2(14.8, 5.8)],
		[Vector2(10, 13), Vector2(6, 13)], [Vector2(6, 13), Vector2(4, 16)], [Vector2(4, 16), Vector2(6, 19)], [Vector2(6, 19), Vector2(11, 18)], [Vector2(11, 18), Vector2(15, 21)]],
}
static var _made := {}


static func texture(kind: String) -> ImageTexture:
	if _made.has(kind):
		return _made[kind]
	var k := 3
	var img := Image.create(PX * k, PX * k, false, Image.FORMAT_RGBA8)
	for y in PX * k:
		for x in PX * k:
			var p := Vector2(x + 0.5, y + 0.5) / k
			var d := INF
			for l in LINES[kind]:
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])))
			img.set_pixel(x, y, Color(1, 1, 1, clampf((1.25 - d) * k + 0.5, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(PX, PX))
	_made[kind] = tex
	return tex
