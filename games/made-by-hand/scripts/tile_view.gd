extends Control
## Draws one board cell from TileStyle.describe(). Ignores input so the board
## tray receives swipes. Each tile shows tier, glyph and name, never color alone.
## Text sizes follow the Text size setting. A long name wraps to two lines and
## shrinks only if two lines still do not fit, so a large size never overlaps
## the glyph.
const Style = preload("res://scripts/tile_style.gd")
const Rules = preload("res://scripts/rules.gd")
const GLYPH_PX: int = 34
const TEXT_PX: int = 16
const MIN_NAME_PX: int = 12
const CELL_PX: int = 88
const PAD: float = 6.0
const NAME_PAD: float = 2.0
const NAME_LINES: int = 2
## Display-only break points for long names. The accessible name is never changed.
const HYPHEN_NAMES: Dictionary = {"Masterpiece": "Master-piece"}

const FRAME_INSET: float = 5.0
const FRAME_PX: int = 3
const FRAME_RADIUS: int = 8

var look: Dictionary = {}
var text_scale: float = 1.0
var framed: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(CELL_PX, CELL_PX)


## Shows a tile at board index 0..15 and sets its accessible name. A Slop gets
## the same name as a real tile unless the tell is Labeled (see TileStyle).
## framed marks the tile that holds a new tier on this board.
func show_tile(tile: Variant, tell: String, index: int, scale: float, high_contrast: bool = false, framed_tile: bool = false) -> void:
	look = Style.describe(tile, tell, high_contrast)
	text_scale = scale
	self.framed = framed_tile
	var row: int = index / Rules.SIZE + 1
	var column: int = index % Rules.SIZE + 1
	var new_note: String = ", new on this board" if framed else ""
	accessibility_name = "Row %d, column %d: %s%s" % [row, column, str(look["label"]), new_note]
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = look.get("fill", Color(Style.SLOT_FILL))
	shape.border_color = look.get("outline", Color(Style.OUTLINE))
	shape.set_border_width_all(int(look.get("outline_width", 2)))
	shape.set_corner_radius_all(12)
	draw_style_box(shape, rect)
	if look.get("kind", "empty") == "empty":
		return
	var font: Font = get_theme_default_font()
	var text_px: int = roundi(float(TEXT_PX) * text_scale)
	var shown: String = HYPHEN_NAMES.get(str(look["name"]), str(look["name"]))
	var name: Dictionary = fit_name(font, shown, rect.size.x - NAME_PAD * 2.0, text_px)
	var lines: PackedStringArray = name["lines"]
	var name_px: int = int(name["px"])
	var line_h: float = font.get_height(name_px)
	var name_top: float = rect.size.y - PAD - line_h * float(lines.size())
	var tier_bottom: float = _draw_tier(font, text_px)
	_draw_glyph(font, rect, tier_bottom, name_top)
	for i in range(lines.size()):
		var line: String = lines[i]
		var w: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px).x
		draw_string(font, Vector2((rect.size.x - w) * 0.5, name_top + font.get_ascent(name_px) + float(i) * line_h),
			line, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, look["ink"])
	if str(look["badge"]) != "":
		_draw_badge(font, rect, text_px)
	if framed:
		_draw_frame(rect)


## A second, thicker ink outline inset from the tile edge. Static, so it stays
## visible under reduce motion.
func _draw_frame(rect: Rect2) -> void:
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = look["ink"]
	ring.set_border_width_all(FRAME_PX)
	ring.set_corner_radius_all(FRAME_RADIUS)
	draw_style_box(ring, rect.grow(-FRAME_INSET))


## Word-wraps a name into at most NAME_LINES lines. A word too long for the
## width is hyphenated. The font shrinks (never below MIN_NAME_PX) only when the
## name still needs more lines. Returns {lines, px}.
static func fit_name(font: Font, text: String, width: float, px: int) -> Dictionary:
	var size: int = px
	var lines: PackedStringArray = wrap_words(font, text, width, size)
	while size > MIN_NAME_PX and lines.size() > NAME_LINES:
		size -= 1
		lines = wrap_words(font, text, width, size)
	return {"lines": lines, "px": size}


static func wrap_words(font: Font, text: String, width: float, px: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var current: String = ""
	# A hyphen is a break point: "Master-piece" wraps as "Master-" and "piece".
	for word in text.replace("-", "- ").split(" "):
		var trial: String = word if current == "" else current + " " + word
		if _width(font, trial, px) <= width:
			current = trial
			continue
		if current != "":
			lines.append(current)
		current = word
		while current.length() > 1 and _width(font, current, px) > width:
			var cut: int = current.length() - 1
			while cut > 1 and _width(font, current.left(cut) + "-", px) > width:
				cut -= 1
			lines.append(current.left(cut) + "-")
			current = current.substr(cut)
	if current != "":
		lines.append(current)
	return lines


static func _width(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _draw_tier(font: Font, px: int) -> float:
	var ink: Color = look["ink"]
	draw_string(font, Vector2(PAD + 1.0, PAD + font.get_ascent(px)), "T%d" % int(look["tier"]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	return PAD + font.get_height(px)


func _draw_glyph(font: Font, rect: Rect2, top: float, bottom: float) -> void:
	var ink: Color = look["ink"]
	var glyph: String = look["glyph"]
	var px: int = maxi(mini(roundi(float(GLYPH_PX) * text_scale), roundi((bottom - top) * 0.8)), MIN_NAME_PX)
	var width: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var center: Vector2 = Vector2(rect.size.x * 0.5, (top + bottom) * 0.5) + Vector2(look["offset"])
	draw_set_transform(center, float(look["tilt"]), Vector2.ONE)
	draw_string(font, Vector2(-width * 0.5, px * 0.35), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	for i in range(int(look["strokes"])):
		var y: float = -px * 0.5 + 4.0 + float(i) * 6.0
		draw_line(Vector2(width * 0.5 + 3.0, y), Vector2(width * 0.5 + 9.0, y + 5.0), ink, float(look.get("stroke_width", 2.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_badge(font: Font, rect: Rect2, px: int) -> void:
	var text: String = look["badge"]
	var ink: Color = look["ink"]
	var w: float = _width(font, text, px) + 12.0
	var h: float = font.get_height(px) + 4.0
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.bg_color = ink
	pill.set_corner_radius_all(8)
	draw_style_box(pill, Rect2(rect.size.x - w - PAD, PAD, w, h))
	draw_string(font, Vector2(rect.size.x - w - PAD + 6.0, PAD + 2.0 + font.get_ascent(px)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#FFFDF7"))
