extends Control
## Small drawn marks, so no screen depends on a font having a symbol.

const CardFace = preload("res://scripts/kit/card_face.gd")

var kind := "suit"
var suit := "S"
var ink := Color.WHITE
var paper := Color("#FFFBF1")


static func make(what: String, side_px: float, color: Color, suit_code: String = "S") -> Control:
	var m := new()
	m.kind = what
	m.suit = suit_code
	m.ink = color
	m.custom_minimum_size = Vector2(side_px, side_px)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return m


func _draw() -> void:
	var c := size * 0.5
	var u := minf(size.x, size.y)
	match kind:
		"suit":  # a cream disc keeps red and black suits readable on navy
			draw_circle(c, u * 0.5, paper, true, -1.0, true)
			CardFace.draw_suit(self, suit, c, u * 0.62, ink)
		"menu":
			for i in [-1, 0, 1]:
				draw_line(c + Vector2(-u * 0.3, i * u * 0.2), c + Vector2(u * 0.3, i * u * 0.2), ink, 3.0, true)
		"dealer":
			draw_circle(c, u * 0.46, ink, false, 2.0, true)
			draw_rect(Rect2(c - Vector2(u * 0.13, u * 0.19), Vector2(u * 0.26, u * 0.38)), ink)
		"check":
			draw_polyline(PackedVector2Array([c + Vector2(-0.3, 0.0) * u, c + Vector2(-0.08, 0.24) * u, c + Vector2(0.32, -0.24) * u]), ink, 3.5, true)
