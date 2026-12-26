extends RefCounted
## A drawn arrow for the walk row. The bundled fonts have no arrow letters, and iOS draws
## nothing for letters a font lacks. Drawn the same way as tick.gd.

const PX := 24
## Left-pointing arrow in PX units: shaft, and the two strokes of the head.
const LEFT := [[Vector2(21, 12), Vector2(3, 12)], [Vector2(3, 12), Vector2(10, 5)], [Vector2(3, 12), Vector2(10, 19)]]

static var _made := {}


## "Back" points left in a left-to-right layout and right in a right-to-left one.
static func points_left(back: bool, rtl: bool) -> bool:
	return back != rtl


static func texture(ink: Color, pointing_left: bool) -> ImageTexture:
	var key := [ink, pointing_left]
	if _made.has(key):
		return _made[key]
	var segs: Array = LEFT.duplicate(true)
	if not pointing_left:
		for s in segs:
			for i in 2:
				s[i] = Vector2(PX - s[i].x, s[i].y)
	var img := Image.create(PX * 2, PX * 2, false, Image.FORMAT_RGBA8)
	for y in PX * 2:
		for x in PX * 2:
			var p := Vector2(x + 0.5, y + 0.5) / 2.0
			var d := INF
			for s in segs:
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
			img.set_pixel(x, y, Color(ink, clampf((1.6 - d) * 2.0 + 0.5, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(PX, PX))
	_made[key] = tex
	return tex
