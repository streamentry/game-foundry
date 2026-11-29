extends Control
## Draws one board cell from TileStyle.describe(). Ignores input so the board
## tray receives swipes. Each tile shows tier, glyph and name, never color alone.
const Style = preload("res://scripts/tile_style.gd")
const GLYPH_SIZE: int = 34
const TEXT_SIZE: int = 16
const CELL_PX: int = 96

var look: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(CELL_PX, CELL_PX)


func show_tile(tile: Variant, tell: String) -> void:
	look = Style.describe(tile, tell)
	accessibility_name = str(look["label"])
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = look.get("fill", Color(Style.SLOT_FILL))
	shape.border_color = look.get("outline", Color(Style.OUTLINE))
	shape.set_border_width_all(1 if look.get("kind", "") == "empty" else 2)
	shape.set_corner_radius_all(12)
	draw_style_box(shape, rect)
	if look.get("kind", "empty") == "empty":
		return
	_draw_glyph(rect)
	_draw_labels(rect)


func _draw_glyph(rect: Rect2) -> void:
	var font: Font = get_theme_default_font()
	var ink: Color = look["ink"]
	var glyph: String = look["glyph"]
	var width: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_SIZE).x
	var center: Vector2 = rect.size * 0.5 + Vector2(look["offset"]) + Vector2(0.0, -8.0)
	draw_set_transform(center, float(look["tilt"]), Vector2.ONE)
	draw_string(font, Vector2(-width * 0.5, GLYPH_SIZE * 0.35), glyph,
		HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_SIZE, ink)
	for i in range(int(look["strokes"])):
		var y: float = -GLYPH_SIZE * 0.5 + 4.0 + float(i) * 6.0
		draw_line(Vector2(width * 0.5 + 3.0, y), Vector2(width * 0.5 + 9.0, y + 5.0), ink, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_labels(rect: Rect2) -> void:
	var font: Font = get_theme_default_font()
	var ink: Color = look["ink"]
	draw_string(font, Vector2(7.0, 20.0), "T%d" % int(look["tier"]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, ink)
	var title: String = look["name"]
	var title_width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	draw_string(font, Vector2((rect.size.x - title_width) * 0.5, rect.size.y - 9.0), title,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, ink)
	var badge: String = look["badge"]
	if badge != "":
		var pill: StyleBoxFlat = StyleBoxFlat.new()
		pill.bg_color = ink
		pill.set_corner_radius_all(8)
		draw_style_box(pill, Rect2(rect.size.x - 44.0, 5.0, 38.0, 24.0))
		draw_string(font, Vector2(rect.size.x - 38.0, 23.0), badge,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color("#FFFDF7"))
