extends RefCounted
## Builders for the simple drawing primitives that make up a case room.
## Each primitive is a Dictionary with a "k" kind: rect, disc, arc, line, poly
## or steam. room_view.gd draws them in room units.


static func rect(x: float, y: float, w: float, h: float, c: Color, fill: bool = true, width: float = 3.0) -> Dictionary:
	return {"k": "rect", "r": Rect2(x, y, w, h), "c": c, "fill": fill, "w": width}


static func disc(x: float, y: float, radius: float, c: Color) -> Dictionary:
	return {"k": "disc", "at": Vector2(x, y), "r": radius, "c": c}


static func arc(x: float, y: float, radius: float, a0: float, a1: float, c: Color, width: float = 3.0) -> Dictionary:
	return {"k": "arc", "at": Vector2(x, y), "r": radius, "a0": a0, "a1": a1, "c": c, "w": width}


static func ring(x: float, y: float, radius: float, c: Color, width: float = 3.0) -> Dictionary:
	return arc(x, y, radius, 0.0, TAU, c, width)


static func line(x1: float, y1: float, x2: float, y2: float, c: Color, width: float = 3.0) -> Dictionary:
	return {"k": "line", "a": Vector2(x1, y1), "b": Vector2(x2, y2), "c": c, "w": width}


static func poly(points: Array, c: Color, width: float = 3.0) -> Dictionary:
	return {"k": "poly", "pts": PackedVector2Array(points), "c": c, "w": width}


## Three rising wisps from a base point. lean is the sideways shift at the top
## in room units; the wisps lean that way as the named clue is found.
static func steam(x: float, y: float, c: Color, clue: String, lean: float) -> Dictionary:
	return {"k": "steam", "at": Vector2(x, y), "c": c, "clue": clue, "lean": lean}
