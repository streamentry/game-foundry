extends RefCounted
## A drawn check mark for selected buttons. The bundled fonts have no such letter, and iOS
## draws nothing for letters a font lacks.

const PX := 20
const POINTS := [Vector2(3.5, 10.5), Vector2(8.0, 15.0), Vector2(16.5, 5.0)]

static var _made := {}


static func texture(ink: Color) -> ImageTexture:
	if _made.has(ink):
		return _made[ink]
	var img := Image.create(PX * 2, PX * 2, false, Image.FORMAT_RGBA8)
	for y in PX * 2:
		for x in PX * 2:
			var p := Vector2(x + 0.5, y + 0.5) / 2.0
			var d := INF
			for i in 2:
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, POINTS[i], POINTS[i + 1])))
			img.set_pixel(x, y, Color(ink, clampf((1.6 - d) * 2.0 + 0.5, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(PX, PX))
	_made[ink] = tex
	return tex
