extends Control
## Drawn season emblem: leaf, sun, cloud and blossom. Shape, not color alone,
## identifies the season; the name is always printed beside it.
var season: String = "temperate"


func set_season(value: String) -> void:
	season = value
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.36
	match season:
		"heatwave":
			_sun(c, r)
		"monsoon":
			_cloud(c, r)
		"solar":
			_blossom(c, r)
		_:
			_leaf(c, r)


func _leaf(c: Vector2, r: float) -> void:
	var green: Color = Color("#3E7F55")
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.6), c + Vector2(r * 0.2, -r), c + Vector2(r, -r * 0.2), c + Vector2(-r * 0.2, r)]), green)
	draw_line(c + Vector2(-r * 0.8, r * 0.7), c + Vector2(r * 0.6, -r * 0.7), Color("#EEF3E6"), 2.0)


func _sun(c: Vector2, r: float) -> void:
	var gold: Color = Color("#D9731C")
	draw_circle(c, r * 0.55, gold)
	for i in range(8):
		var a: float = float(i) * TAU / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.7, c + Vector2(cos(a), sin(a)) * r, gold, 3.0)


func _cloud(c: Vector2, r: float) -> void:
	var blue: Color = Color("#3C6E8A")
	draw_circle(c + Vector2(-r * 0.35, -r * 0.1), r * 0.45, blue)
	draw_circle(c + Vector2(r * 0.25, -r * 0.3), r * 0.55, blue)
	draw_rect(Rect2(c.x - r * 0.8, c.y - r * 0.1, r * 1.6, r * 0.5), blue)
	for x in [-0.4, 0.0, 0.4]:
		draw_line(c + Vector2(x * r, r * 0.6), c + Vector2(x * r - r * 0.1, r * 0.95), blue, 2.5)


func _blossom(c: Vector2, r: float) -> void:
	var gold: Color = Color("#E8B42A")
	for i in range(5):
		var a: float = -PI / 2.0 + float(i) * TAU / 5.0
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.55, r * 0.4, gold)
	draw_circle(c, r * 0.3, Color("#8A4F0E"))
