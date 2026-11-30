extends Control
## One board cell. Draws a tier badge, a shape glyph and the growth name, so the
## state never depends on color alone.
const NAMES: Array = ["", "Seed", "Sprout", "Shrub", "Sapling", "Grove", "Orchard",
	"Terrace Farm", "Greenhouse", "Vertical Farm", "Arcology", "Living City"]
const FILLS: Array = [Color("#E6EFD9"), Color("#D8EEC4"), Color("#BFE3A0"), Color("#A3D684"),
	Color("#8ACB86"), Color("#76C3A0"), Color("#E9C25E"), Color("#F0A863"), Color("#92D3CB"),
	Color("#8CC9E0"), Color("#FFD45C"), Color("#FFF0A8")]
const WATER_FILL: Color = Color("#9CCBEF")
const EMPTY_FILL: Color = Color("#D5E0CC")
const EMPTY_EDGE: Color = Color("#A9BBA0")
const INK: Color = Color("#1D3A2F")
const FONT_SIZE: int = 16
const NAME_SCALE_CAP: float = 1.25
const COLUMNS: int = 4

var kind: String = ""
var tier: int = 0
var index: int = -1
var note: String = ""
var text_scale: float = 1.0
var draw_count: int = 0
var _style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(12)
	_style.set_border_width_all(2)


## kind is "" for an empty cell, otherwise "plant" or "water". `cell_index` is the
## board position (0 to 15) used for the accessible name; `cell_note` adds a state word.
func set_cell(new_kind: String, new_tier: int, cell_index: int = -1, cell_note: String = "") -> void:
	kind = new_kind
	tier = new_tier
	index = cell_index
	note = cell_note
	accessibility_name = describe()
	queue_redraw()


func describe() -> String:
	var body: String = "empty"
	if kind == "water":
		body = "Water"
	elif kind == "plant":
		body = "%s, tier %d" % [NAMES[tier], tier]
	var where: String = ""
	if index >= 0:
		where = "Row %d, column %d: " % [floori(float(index) / COLUMNS) + 1, index % COLUMNS + 1]
	return where + body + (", " + note if note != "" else "")


func _draw() -> void:
	draw_count += 1
	if _style == null:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	if kind == "":
		_style.bg_color = EMPTY_FILL
		_style.border_color = EMPTY_EDGE
		draw_style_box(_style, box)
		return
	_style.bg_color = WATER_FILL if kind == "water" else FILLS[clampi(tier, 1, 11)]
	_style.border_color = INK
	draw_style_box(_style, box)
	var font: Font = get_theme_default_font()
	_draw_badge(font)
	# Names stop growing at 125 percent: an 82 px tile cannot hold 150 percent
	# names without breaking words. The accessible name always has the full name.
	var name_size: int = roundi(FONT_SIZE * minf(text_scale, NAME_SCALE_CAP))
	var label: String = "Water" if kind == "water" else NAMES[tier]
	var wrap_width: float = size.x - 6.0
	var block: Vector2 = font.get_multiline_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, wrap_width, name_size)
	var top: float = size.y - 6.0 - block.y
	draw_multiline_string(font, Vector2(3, top + font.get_ascent(name_size)), label, HORIZONTAL_ALIGNMENT_CENTER,
		wrap_width, name_size, 2, INK)
	var center: Vector2 = Vector2(size.x * 0.62, size.y * 0.42)
	var radius: float = size.x * 0.12
	if kind == "water":
		_draw_wave(center, radius)
	else:
		_draw_glyph(center, radius)


## Tier number in a small ink badge at the top-left corner.
func _draw_badge(font: Font) -> void:
	var fs: int = roundi(FONT_SIZE * text_scale)
	var r: float = maxf(size.x * 0.19, float(fs) * 0.62)
	var center: Vector2 = Vector2(4.0 + r, 4.0 + r)
	draw_circle(center, r, INK)
	var text_value: String = str(tier)
	var width: float = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(center.x - width * 0.5, center.y + fs * 0.35), text_value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WATER_FILL if kind == "water" else Color.WHITE)


func _draw_wave(c: Vector2, r: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i in range(13):
		var t: float = float(i) / 12.0
		points.append(c + Vector2((t - 0.5) * r * 3.2, sin(t * TAU) * r * 0.45))
	draw_polyline(points, INK, 3.0)


func _draw_glyph(c: Vector2, r: float) -> void:
	match tier:
		1:
			draw_circle(c, r * 0.5, INK)
		2:
			_triangle(c + Vector2(-r * 0.55, 0), r * 0.9, r * 0.9)
			_triangle(c + Vector2(r * 0.55, 0), r * 0.9, r * 0.9)
		3:
			draw_circle(c + Vector2(0, -r * 0.2), r * 0.7, INK)
			draw_rect(Rect2(c.x - r * 0.1, c.y + r * 0.4, r * 0.2, r * 0.6), INK)
		4:
			_triangle(c + Vector2(0, -r * 0.3), r * 1.1, r * 1.3)
			draw_rect(Rect2(c.x - r * 0.12, c.y + r * 0.8, r * 0.24, r * 0.4), INK)
		5:
			_triangle(c + Vector2(-r * 0.6, 0), r * 0.9, r * 1.0)
			_triangle(c + Vector2(r * 0.6, 0), r * 0.9, r * 1.0)
			_triangle(c + Vector2(0, -r * 0.8), r * 0.9, r * 1.0)
		6:
			draw_arc(c, r, 0.0, TAU, 28, INK, 2.5)
			for offset in [Vector2(0, -r * 0.45), Vector2(-r * 0.45, r * 0.35), Vector2(r * 0.45, r * 0.35)]:
				draw_circle(c + offset, r * 0.2, INK)
		7:
			draw_rect(Rect2(c.x - r, c.y + r * 0.35, r * 2.0, r * 0.65), INK)
			draw_rect(Rect2(c.x - r * 0.7, c.y - r * 0.25, r * 1.4, r * 0.6), INK)
			draw_rect(Rect2(c.x - r * 0.4, c.y - r * 0.85, r * 0.8, r * 0.6), INK)
		8:
			draw_rect(Rect2(c.x - r, c.y, r * 2.0, r * 0.9), INK)
			draw_circle(Vector2(c.x, c.y), r, INK)
			draw_rect(Rect2(c.x - r * 0.08, c.y - r * 1.0, r * 0.16, r * 0.8), FILLS[clampi(tier, 1, 11)])
		9:
			draw_rect(Rect2(c.x - r * 0.5, c.y - r * 1.0, r, r * 2.0), INK)
			for step in range(3):
				var y: float = c.y - r * 0.6 + step * r * 0.55
				draw_line(Vector2(c.x - r * 0.5, y), Vector2(c.x + r * 0.5, y), FILLS[clampi(tier, 1, 11)], 2.0)
		10:
			draw_rect(Rect2(c.x - r * 0.6, c.y - r * 0.4, r * 1.2, r * 1.4), INK)
			_triangle(Vector2(c.x, c.y - r * 1.2), r * 1.4, r * 0.8)
		_:
			draw_rect(Rect2(c.x - r * 1.0, c.y - r * 0.2, r * 0.8, r * 1.2), INK)
			draw_rect(Rect2(c.x + r * 0.2, c.y - r * 1.0, r * 0.8, r * 2.0), INK)


## Triangle pointing up with its base centred at `base` and a given width and height.
func _triangle(base: Vector2, width: float, height: float) -> void:
	var points: PackedVector2Array = PackedVector2Array([
		base + Vector2(-width * 0.5, 0), base + Vector2(width * 0.5, 0), base + Vector2(0, -height)])
	draw_colored_polygon(points, INK)
